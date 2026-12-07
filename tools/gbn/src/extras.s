; FF1 native engine: Extras from the title menu (owner's list, 2026-11-24): the sound test (every
; one of FF1's 24 songs, from the user's ROM through our music engine) and the bestiary (the
; monsters met in battle, kept for all save files). Our own code; code bank EXTRA_BANK.
EXTRA_BANK = 107
ST_FIRST   = $41            ; FF1's songs $41-$58
ST_N       = 24

section bank 107, $4000
ex_menu:    jp ex_menu2                     ; (the list grows with the rewards: ex_menu2)
ex_title:   db "Extras", 0
ex_l0:      db "Sound Test", 0
ex_l1:      db "Bestiary", 0

; ---- the sound test: left / right a song, A plays it, B back
st_main:    call scr_open
            ld bc, $0000
            ld de, $1403
            call scr_win
            ld bc, $0101
            call pen_at
            ld hl, st_title
            call pen_str
            ld bc, $0003
            ld de, $140F
            call scr_win
            ld bc, $0205
            call pen_at
            ld hl, st_l0
            call pen_str
            ld bc, $020A
            call pen_at
            ld hl, st_h0
            call pen_str
            ld bc, $020C
            call pen_at
            ld hl, st_h1
            call pen_str
            ld bc, $020E
            call pen_at
            ld hl, st_h2
            call pen_str
            call .num
            call scr_show
.l:         ld bc, $0205                    ; (the hand before "Song", as the other lists:
                                            ;   after it, it met the number or the label)
            call cur_txt
            call scr_frame
            ldh a, [pad_new]
            bit 1, a
            jr nz, .x
            bit 0, a
            jr nz, .play
            ld b, 1
            bit 4, a
            jr nz, .ch
            ld b, ST_N - 1
            bit 5, a
            jr z, .l
.ch:        ld a, [st_i]                    ; (wraps)
            add a, b
            cp ST_N
            jr c, .s
            sub ST_N
.s:         ld [st_i], a
            call .num
            call scr_upd
            jr .l
.play:      call sc_feed                    ; (the Sound Test code: loc.s SC_MARK)
            ld a, [st_i]
            add a, ST_FIRST
            call snd_track
            ld bc, $0208                    ; ("Now playing" under its name)
            call pen_at
            ld hl, st_now
            call pen_str
            call scr_upd
            jr .l
.x:         ret
.num:       ld bc, $0A05                    ; the song's number, 01-24, and its count
            call pen_at
            ld a, [st_i]
            inc a
            call nf_a
            ld b, 2
            call pen_num
            ld hl, st_of
            call pen_str
            ld bc, $0208                    ; (not playing it yet: no "Now playing")
            call pen_at
            ld b, 16
            call pen_sp
            ld bc, $0207                    ; its name (owner's audit, 2026-11-25: ours, by where
            call pen_at                     ;   FF1 plays it)
            ld b, 16
            call pen_sp
            ld bc, $0207
            call pen_at
            ld a, [st_i]
            add a, a
            ld l, a
            ld h, 0
            ld de, st_names
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp pen_str
st_title:   db "Sound Test", 0
st_l0:      db "Song", 0
st_of:      db " / 24", 0
st_h0:      db "Control Pad: song", 0   ; (Lot Check: Nintendo's names)
st_h1:      db "A Button: play", 0
st_h2:      db "B Button: back", 0
; ---- name entry: Start with no name types one of the job's preset names, at random (owner,
; 2026-11-25; base and promoted jobs share a list: Warrior / Knight .. Black Mage / Wizard)
ni_preset:  ld a, [eqm_cls]
            cp 6
            jr c, .j
            sub 6
.j:         add a, a
            ld l, a
            ld h, 0
            ld de, np_tab
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]                     ; B = how many
            ld b, a
            ldh a, [rDIV]
.m:         cp b
            jr c, .k
            sub b
            jr .m
.k:         ld c, a                         ; (not the one just shown again)
            ld a, [np_last]
            cp c
            jr nz, .ok
            inc c
            ld a, c
            cp b
            jr c, .ok
            ld c, 0
.ok:        ld a, c
            ld [np_last], a
            ld e, a                         ; HL = the name (6 letters, blanks after)
            add a, a
            add a, e
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld a, [pg_mem]                  ; DE = the member's name
            ld e, a
            add a, a
            add a, e
            add a, a
            add a, low(pg_names)
            ld e, a
            ld a, high(pg_names)
            adc a, 0
            ld d, a
            ld bc, $0600                    ; B = 6 letters, C = its length
.c:         ld a, [hl+]
            ld [de], a
            inc de
            cp $20
            jr z, .s
            inc c
.s:         dec b
            jr nz, .c
            ld a, c
            ld [ni_len], a
            ld a, 1
            ld [ni_pre], a
            ret
np_tab:     dw np_0, np_1, np_2, np_3, np_4, np_5
np_0:       db 12
            db 65, 114, 103, 117, 115, 32
            db 65, 114, 116, 104, 117, 114
            db 65, 114, 117, 115, 32, 32
            db 66, 97, 110, 111, 110, 32
            db 66, 97, 114, 111, 110, 32
            db 68, 101, 115, 104, 32, 32
            db 68, 117, 110, 101, 32, 32
            db 68, 111, 109, 97, 32, 32
            db 71, 105, 111, 116, 116, 32
            db 76, 101, 111, 32, 32, 32
            db 83, 97, 115, 117, 117, 110
            db 90, 101, 122, 97, 32, 32
np_1:       db 11
            db 66, 97, 107, 117, 32, 32
            db 66, 105, 103, 103, 115, 32
            db 66, 108, 97, 110, 107, 32
            db 67, 117, 114, 116, 105, 115
            db 68, 97, 114, 121, 108, 32
            db 71, 101, 114, 97, 100, 32
            db 75, 101, 108, 103, 97, 32
            db 80, 117, 99, 107, 32, 32
            db 83, 97, 114, 105, 115, 97
            db 84, 117, 115, 115, 32, 32
            db 87, 101, 100, 103, 101, 32
np_2:       db 12
            db 65, 114, 118, 105, 115, 32
            db 83, 112, 117, 100, 32, 32
            db 67, 105, 110, 110, 97, 32
            db 77, 121, 114, 111, 110, 32
            db 68, 111, 114, 103, 97, 110
            db 68, 117, 110, 99, 97, 110
            db 71, 111, 114, 110, 32, 32
            db 77, 97, 100, 117, 105, 110
            db 77, 97, 114, 99, 117, 115
            db 79, 119, 97, 105, 110, 32
            db 79, 119, 122, 101, 114, 32
            db 87, 97, 108, 122, 32, 32
np_3:       db 12
            db 68, 117, 97, 110, 101, 32
            db 69, 108, 97, 121, 110, 101
            db 68, 105, 111, 110, 32, 32
            db 74, 111, 106, 111, 32, 32
            db 71, 105, 108, 108, 32, 32
            db 75, 108, 117, 89, 97, 32
            db 75, 111, 114, 121, 32, 32
            db 76, 97, 108, 105, 98, 111
            db 76, 111, 108, 97, 32, 32
            db 77, 105, 100, 32, 32, 32
            db 84, 111, 116, 32, 32, 32
            db 89, 117, 114, 97, 32, 32
np_4:       db 14
            db 69, 108, 105, 97, 32, 32
            db 74, 101, 110, 105, 99, 97
            db 71, 108, 111, 114, 105, 97
            db 83, 104, 97, 114, 111, 110
            db 75, 117, 107, 117, 32, 32
            db 76, 117, 99, 97, 32, 32
            db 77, 105, 107, 111, 116, 111
            db 78, 111, 97, 104, 32, 32
            db 76, 121, 110, 110, 32, 32
            db 82, 117, 98, 121, 32, 32
            db 83, 97, 114, 97, 32, 32
            db 83, 97, 114, 105, 110, 97
            db 70, 97, 121, 101, 32, 32
            db 83, 104, 101, 114, 107, 111
np_5:       db 12
            db 68, 101, 108, 105, 108, 97
            db 76, 101, 111, 32, 32, 32
            db 71, 105, 108, 108, 101, 115
            db 71, 117, 110, 103, 104, 111
            db 66, 111, 114, 103, 105, 110
            db 72, 111, 109, 97, 99, 32
            db 75, 111, 107, 107, 111, 108
            db 75, 111, 107, 111, 32, 32
            db 78, 105, 110, 97, 32, 32
            db 83, 116, 101, 108, 108, 97
            db 84, 111, 112, 97, 112, 97
            db 90, 111, 107, 32, 32, 32
st_now:     db "Now playing", 0
st_names:   dw st_n0, st_n1, st_n2, st_n3, st_n4, st_n5, st_n6, st_n7, st_n8, st_n9, st_n10, st_n11, st_n12, st_n13, st_n14, st_n15, st_n16, st_n17, st_n18, st_n19, st_n20, st_n21, st_n22, st_n23
st_n0:      db 80, 114, 101, 108, 117, 100, 101, 0
st_n1:      db 79, 112, 101, 110, 105, 110, 103, 32, 84, 104, 101, 109, 101, 0
st_n2:      db 69, 110, 100, 105, 110, 103, 32, 84, 104, 101, 109, 101, 0
st_n3:      db 77, 97, 105, 110, 32, 84, 104, 101, 109, 101, 0
st_n4:      db 83, 97, 105, 108, 105, 110, 103, 32, 83, 104, 105, 112, 0
st_n5:      db 65, 105, 114, 115, 104, 105, 112, 0
st_n6:      db 84, 111, 119, 110, 0
st_n7:      db 67, 97, 115, 116, 108, 101, 0
st_n8:      db 69, 97, 114, 116, 104, 32, 67, 97, 118, 101, 0
st_n9:      db 77, 97, 116, 111, 121, 97, 39, 115, 32, 67, 97, 118, 101, 0
st_n10:      db 77, 97, 114, 115, 104, 32, 67, 97, 118, 101, 0
st_n11:      db 85, 110, 100, 101, 114, 115, 101, 97, 32, 83, 104, 114, 105, 110, 101, 0
st_n12:      db 70, 108, 111, 97, 116, 105, 110, 103, 32, 67, 97, 115, 116, 108, 101, 0
st_n13:      db 84, 101, 109, 112, 108, 101, 32, 111, 102, 32, 67, 104, 97, 111, 115, 0
st_n14:      db 83, 104, 111, 112, 0
st_n15:      db 66, 97, 116, 116, 108, 101, 0
st_n16:      db 77, 101, 110, 117, 0
st_n17:      db 71, 97, 109, 101, 32, 79, 118, 101, 114, 0
st_n18:      db 86, 105, 99, 116, 111, 114, 121, 0
st_n19:      db 75, 101, 121, 32, 73, 116, 101, 109, 0
st_n20:      db 70, 111, 114, 109, 97, 116, 105, 111, 110, 0
st_n21:      db 83, 97, 118, 101, 100, 0
st_n22:      db 82, 101, 99, 111, 118, 101, 114, 121, 0
st_n23:      db 84, 114, 101, 97, 115, 117, 114, 101, 0


; ---- the bestiary: the 128 monsters in FF1's order, the ones met in battle by name (kept in
; cart RAM bank 1 for every save file; Lot Check: cart RAM on only meanwhile); A on a met one:
; its battle picture (FF1's graphics and colours from the user's ROM, drawn by the battle's
; own loaders) and its stats from the ROM; left / right the next met one, B back
BS_RAM     = $BF80          ; "BE", 16 bytes (a bit per enemy id), a check (xor, $5A)
BS_TAB     = $6800          ; BTL_DATA (battle.py bestiary_tab): formation, egp, type, 0
BS_ROWS    = 13
bs_cur     = bt_sbuf        ; (battle scratch: free outside battle)
bs_top     = bt_sbuf + 1
bs_hold    = bt_sbuf + 2
bs_col     = bt_sbuf + 3
bs_bits    = bt_sbuf + 4    ; 16
bs_bv      = bt_sbuf + 20
bs_maxr    = bt_sbuf + 21
bs_rec     = bt_sbuf + 24   ; 4
bs_x0      = bt_sbuf + 28
bs_y0      = bt_sbuf + 29
bs_x1      = bt_sbuf + 30
bs_y1      = bt_sbuf + 31
bs_ax      = bt_sbuf + 32   ; the picture's area: x, y, width, height
bs_ay      = bt_sbuf + 33
bs_aw      = bt_sbuf + 34
bs_ah      = bt_sbuf + 35
bs_w       = bt_sbuf + 36
bs_h       = bt_sbuf + 37
bs_kc      = bt_sbuf + 38   ; the Bestiary code's watch: keys matched so far (bs_kfeed)
BS_NM      = bt_stage + 200 ; a name (20)
BS_ST      = bt_stage + 232 ; the stats (20)
BS_ART     = $C500          ; the picture's cells (tile, attribute; GR_A / GR_B: only used
                            ;   from scr_show on)

bs_main:    xor a
            ld [bs_pg], a
            call bs_page0                   ; (bs_page; the code's watch cleared)
.re:        call bs_lscr
.l:         ld a, [sf_row]                  ; (the list's rows all up: the hand's rule as
            cp 18                           ;   on every screen again)
            jr c, .l0
            xor a
            ld [sf_hk], a
.l0:        ld a, [bs_cur]                  ; the hand before the name
            ld b, a
            ld a, [bs_top]
            ld c, a
            ld a, b
            sub c
            add a, 4
            ld c, a
            ld b, 3
            call cur_txt
            call scr_frame
            call bs_flipk                   ; (bs_flip; the code entered: every monster met)
            call bs_pad
            bit 1, a
            jr nz, .bx
            bit 2, a                        ; SELECT: the other page (Dawn of Souls' monsters,
            jp nz, .sl                      ;   once one is met)
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [bs_cur]
            bit 7, b
            jr nz, .dn
            bit 6, b
            jr nz, .up
            bit 4, b
            jr nz, .pd
            bit 5, b
            jr z, .l
            ld a, [bs_top]                  ; left / right: a page back / on, the list moved
            sub BS_ROWS                     ;   and the hand kept on its row
            jr nc, .lt
            xor a
.lt:        ld [bs_top], a
            ld a, [bs_cur]
            sub BS_ROWS
            jr nc, .pg
            xor a
            jr .pg
.pd:        ld a, [bs_n]
            sub BS_ROWS
            ld c, a                         ; (the last top row)
            ld a, [bs_top]
            add a, BS_ROWS
            cp c
            jr c, .pt
            ld a, c
.pt:        ld [bs_top], a
            ld a, [bs_n]
            ld c, a
            ld a, [bs_cur]
            add a, BS_ROWS
            cp c
            jr c, .pg
            ld a, c
            dec a
.pg:        ld [bs_cur], a
            call bs_fix
            call bs_names
            call bs_upd
            jp .l
.dn:        inc a
            ld hl, bs_n
            cp [hl]
            jr c, .mv
            xor a
            jr .mv
.up:        dec a
            cp $FF
            jr nz, .mv
            ld a, [bs_n]
            dec a
.mv:        ld [bs_cur], a
            ld a, [bs_top]
            push af
            call bs_fix
            pop bc
            ld a, [bs_top]
            cp b
            jr z, .l
            call bs_names                   ; (scrolled: the names again)
            call bs_upd
            jp .l
.bx:        call bs_home
            xor a
            ld [sf_hk], a
            jp bs_ff1                       ; (FF1's battle banks again)
.sl:        call bs_other
            jp z, .l
            call bs_home
            xor a
            ld [sf_hk], a
            jp .re
.a:         call bs_home
            xor a
            ld [sf_hk], a
            ld a, [bs_cur]
            call bs_seen
            jr z, .l
            call bs_ent2                    ; (the entry; the Arena's pick: ar_main)
            jr .re

; the directions repeat while held (20 frames, then every 4)
bs_pad:     ldh a, [pad]
            and $F0
            jr z, .z
            ldh a, [pad_new]
            and $F0
            jr nz, .z
            ld hl, bs_hold
            inc [hl]
            ld a, [hl]
            cp 20
            jr c, .n
            ld a, [sf_row]                  ; (the list's last scroll still going up: the
            cp 18                           ;   next waits, so every row is seen; owner,
            jr c, .n                        ;   2026-11-25: the bottom rows lagged)
            ld [hl], 16
            ld a, SFX_MOVE
            ld [sfx_req], a
            ldh a, [pad]
            and $F0
            ld b, a
            ldh a, [pad_new]
            or b
            ret
.z:         xor a
            ld [bs_hold], a
.n:         ldh a, [pad_new]
            ret

; bs_top so that bs_cur is among the 13 rows shown
bs_fix:     ld a, [bs_cur]
            ld b, a
            ld a, [bs_top]
            cp b
            jr z, .x
            jr c, .lo
            ld a, b
            jr .s
.lo:        add a, BS_ROWS - 1
            cp b
            ret nc
            ld a, b
            sub BS_ROWS - 1
.s:         ld [bs_top], a
.x:         ret

; enemy A met? NZ if so
bs_seen:    call bs_bit
            ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and $0F
            ld e, a
            ld d, 0
            ld hl, bs_bits
            add hl, de
            ld a, [hl]
            inc c
.s:         dec c
            jr z, .t
            rrca
            jr .s
.t:         and 1
            ret

; the list screen
bs_lscr:    xor a                           ; ($9800 shown; $9C00 to be filled whole first)
            ld [sf_mx], a
            ld [bs_vis], a
            ld [bs_ini], a
            ld [bs_pend], a
            call bs_fix
            call scr_open
            ld bc, $0000
            ld de, $1403
            call scr_win
            ld bc, $0101
            call pen_at
            ld hl, bs_title
            ld a, [bs_pg]
            and a
            jr z, .t0
            ld hl, bs_dtl
.t0:        call pen_str
            ld bc, $0C01                    ; met / 128 (Dawn of Souls: met / 67 from column 14)
            ld a, [bs_pg]
            and a
            jr z, .c0
            ld b, $0E
.c0:        call pen_at
            ld hl, bs_bits
            ld c, 16
            ld e, 0
.b:         ld a, [hl+]
            ld b, 8
.i:         rrca
            jr nc, .n
            inc e
.n:         dec b
            jr nz, .i
            dec c
            jr nz, .b
            ld a, [bs_pg]
            and a
            jr nz, .cd
            ld a, e
            call nf_a
            ld b, 3
            call pen_num
            ld hl, bs_of
            jr .cs
.cd:        ld a, e
            call nf_a
            ld b, 2
            call pen_num
            call bs_dof
.cs:        call pen_str
            ld bc, $0003
            ld de, $140F
            call scr_win
            call bs_names
            jp scr_show
; the 13 rows of names from bs_top
bs_names:   xor a
.r:         push af
            add a, 4
            ld c, a
            ld b, 3
            call pen_at
            pop af
            push af
            ld b, a
            ld a, [bs_top]
            add a, b
            push af
            call bs_seen
            jr z, .u
            pop af
            call bs_name
            ld hl, BS_NM
            jr .w
.u:         pop af                          ; (unseen: its number, "012 - - - - -";
            inc a                           ;   owner's audit, 2026-11-25)
            ld c, $2F
.hd:        inc c
            sub 100
            jr nc, .hd
            add a, 100
            push af
            ld a, c
            call pen_ch
            pop af
            ld c, $2F
.td:        inc c
            sub 10
            jr nc, .td
            add a, 10 + $30
            push af
            ld a, c
            call pen_ch
            pop af
            call pen_ch
            ld a, $20
            call pen_ch
            ld hl, bs_unk
            ld b, 11
            jr .c
.w:         ld b, 15
.c:         ld a, [hl]
            and a
            jr z, .sp
            inc hl
            call pen_ch
            dec b
            jr nz, .c
            jr .e
.sp:        ld a, $20
            call pen_ch
            dec b
            jr nz, .sp
.e:         pop af
            inc a
            cp BS_ROWS
            jr c, .r
            ret
; enemy A's name -> BS_NM
bs_name:    call bs_sel                     ; (its battle set: bs_loc, bs_bk)
            ld a, [bs_loc]
            ld l, a
            ld h, 0
            add hl, hl
            ld de, B_NAMES
            add hl, de
            ld de, BS_NM
            ld bc, 2
            ld a, [bs_bk]
            call far_copy
            ld a, [BS_NM]
            ld l, a
            ld a, [BS_NM + 1]
            ld h, a
            ld de, BS_NM
            ld bc, 20
            ld a, [bs_bk]
            jp far_copy
bs_title:   db "Bestiary", 0
bs_of:      db "/128", 0
bs_unk:     db "- - - - -", 0

; ---- an entry: the picture and the stats (Chaos: the picture over the top 12 rows)
bs_entry:   call scr_open
            ld a, [bs_cur]
            call bs_sel
            ld a, [bs_loc]                  ; the stats
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, B_STATS
            add hl, de
            ld de, BS_ST
            ld bc, 20
            ld a, [bs_bk]
            call far_copy
            ld a, [bs_loc]                  ; its record: formation, egp, type
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, BS_TAB
            add hl, de
            ld de, bs_rec
            ld bc, 4
            ld a, [bs_bk]
            call far_copy
            ld a, [bs_rec + 2]
            cp 4
            jr z, .ch
            ld bc, $0003                    ; others: the picture in cols 0-7, rows 3-10
            ld de, $0808
            call bs_art
            ld bc, $0000
            ld de, $1403
            call scr_win
            ld bc, $0101
            call pen_at
            ld a, [bs_cur]
            call bs_name
            ld hl, BS_NM
            call pen_str
            ld bc, $0803
            ld de, $0C08
            call scr_win
            ld hl, bs_lab                   ; HP, Attack, Defense, Evade, EXP, Gil
            ld bc, $0904
            call pen_at
            call pen_str
            ld bc, $0E04
            ld hl, BS_ST + E_HPMAX
            call bs_n5
            ld bc, $1005
            ld a, [BS_ST + E_DMG]
            call bs_n3
            ld bc, $1006
            ld a, [BS_ST + E_ABSORB]
            call bs_n3
            ld bc, $1007
            ld a, [BS_ST + E_EVADE]
            call bs_n3
            ld bc, $0E08
            ld hl, BS_ST + E_EXP
            call bs_n5
            ld bc, $0E09
            ld hl, BS_ST + E_GP
            call bs_n5
            ld bc, $000B
            ld de, $1407
            call scr_win
            ld a, 16
            ld [bs_maxr], a
            ld c, 12
            ld a, [BS_ST + E_WEAK]
            ld hl, bs_weak
            ld de, bs_elem
            call bs_lst
            ld a, [BS_ST + E_RESIST]
            ld hl, bs_res
            ld de, bs_elem
            call bs_lst
            ld a, [BS_ST + E_CAT]           ; (only the two traits whose meaning is sure:
            and $88                         ;   Undead (Harm / Dia), Regen (HP back each
            ld hl, bs_type                  ;   round); the family bits are left out)
            ld de, bs_cats
            call nz, bs_lst
            jr .sh
.ch:        ld bc, $0000                    ; Chaos: the picture over rows 0-11
            ld de, $140C
            call bs_art
            ld bc, $000C
            ld de, $1406
            call scr_win
            ld bc, $010D
            call pen_at
            ld a, [bs_cur]
            call bs_name
            ld hl, BS_NM
            call pen_str
            ld bc, $010E
            call pen_at
            ld hl, bs_hp
            call pen_str
            ld bc, $030E
            ld hl, BS_ST + E_HPMAX
            call bs_n5
            ld bc, $090E
            call pen_at
            ld hl, bs_atk
            call pen_str
            ld bc, $100E
            ld a, [BS_ST + E_DMG]
            call bs_n3
            ld a, 15
            ld [bs_maxr], a
            ld c, 15
            ld a, [BS_ST + E_WEAK]
            ld hl, bs_weak
            ld de, bs_elem
            call bs_lst
            ld a, 16
            ld [bs_maxr], a
            ld c, a
            ld a, [BS_ST + E_RESIST]
            ld hl, bs_res
            ld de, bs_elem
            call bs_lst
.sh:        call scr_show
.l:         call scr_frame
            ldh a, [pad_new]
            bit 1, a
            ret nz
            bit 0, a                        ; A: the detail page (bs_detail)
            jr nz, .dt
            ld b, 1
            bit 4, a
            jr nz, .mv
            ld b, $FF
            bit 5, a
            jr z, .l
.mv:        ld a, [bs_n]                    ; the next met one that way (wraps)
            dec a
            ld c, a
            ld a, [bs_cur]
            ld e, a
.nx:        add a, b
            cp $FF
            jr nz, .n0
            ld a, [bs_n]
            dec a
.n0:        ld hl, bs_n
            cp [hl]
            jr c, .n1
            xor a
.n1:        push af
            push bc
            push de
            call bs_seen
            pop de
            pop bc
            jr nz, .f
            pop af
            dec c
            jr nz, .nx
            jr .l
.f:         pop af
            ld [bs_cur], a
            jp bs_entry
.dt:        call bs_detail
            ret c                           ; (B there: the list)
            jp bs_entry
; the number at [HL] (2 bytes) in 5 digits at cell (B, C); A in 3
bs_n5:      push hl
            call pen_at
            pop hl
            call nf_w
            ld b, 5
            jp pen_num
bs_n3:      push af
            call pen_at
            pop af
            call nf_a
            ld b, 3
            jp pen_num
; a list: label HL at (1, C), the names (table DE) of the bits of A from column 8, wrapped
; (rows up to bs_maxr); "None" / "All"; C -> the next row
bs_lst:     ld [bs_bv], a
            push de
            push bc
            push hl
            ld b, 1
            call pen_at
            pop hl
            call pen_str
            pop bc
            pop de
            ld a, 8
            ld [bs_col], a
            ld a, [bs_bv]
            and a
            ld hl, bs_none
            jr z, .one
            inc a
            ld hl, bs_all
            jr z, .one
            ld b, 8
.k:         ld a, [bs_bv]
            rrca
            ld [bs_bv], a
            jr nc, .nk
            ld a, [de]                      ; the name, its length
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            dec de
            push hl
            push bc
            ld b, 0
.ln:        ld a, [hl+]
            and a
            jr z, .lt
            inc b
            jr .ln
.lt:        ld a, [bs_col]                  ; fits on this row? (up to column 18)
            add a, b
            cp 20
            jr c, .ft
            ld a, [bs_maxr]
            cp c
            jr z, .full
            inc c
            ld a, 8
            ld [bs_col], a
            add a, b
.ft:        inc a
            ld [bs_col], a                  ; (the next word's column)
            sub b
            dec a
            ld b, a                         ; B = this word's column, C = the row
            pop af                          ; (A: the bits left; the old row dropped)
            pop hl                          ; the name
            push af
            push bc
            push de
            call pen_at
            call pen_str
            pop de
            pop bc
            pop af
            ld b, a
            jr .nk
.full:      pop bc
            pop hl
            jr .x
.nk:        inc de
            inc de
            dec b
            jr nz, .k
.x:         inc c
            ret
.one:       push bc
            ld b, 8
            call pen_at
            call pen_str
            pop bc
            inc c
            ret
bs_lab:     db "HP", $0A, "Attack", $0A, "Defense", $0A, "Evade", $0A, "EXP", $0A, "Gil", 0
bs_hp:      db "HP", 0
bs_atk:     db "Attack", 0
bs_weak:    db "Weak", 0
bs_res:     db "Resist", 0
bs_type:    db "Trait", 0
bs_none:    db "None", 0
bs_all:     db "All", 0
bs_elem:    dw .e0, .e1, .e2, .e3, .e4, .e5, .e6, .e7     ; FF1's element bits
.e0:        db "Status", 0
.e1:        db "Stone", 0
.e2:        db "Time", 0
.e3:        db "Death", 0
.e4:        db "Fire", 0
.e5:        db "Ice", 0
.e6:        db "Bolt", 0
.e7:        db "Earth", 0
bs_cats:    dw .c0, .c0, .c0, .c3, .c0, .c0, .c0, .c7     ; FF1's enemy categories $08 / $80
.c0:        db 0
.c3:        db "Undead", 0
.c7:        db "Regen", 0

; ---- the picture of enemy [bs_cur] (record bs_rec) centred in the area B, C, D x E (LCD off):
; FF1's formation that shows it through the battle's own loaders (tiles $12-$7F at $9120,
; DMG shading, positions, fiend / Chaos TSA), then the tiles moved to $8920 ($92-$FF: the
; font stays at $9000) and the cells into the area
bs_art:     ld a, b
            ld [bs_ax], a
            ld a, c
            ld [bs_ay], a
            ld a, d
            ld [bs_aw], a
            ld a, e
            ld [bs_ah], a
            ld a, [bs_rec + 2]
            cp $FF
            ret z
            ld a, [bs_rec]                  ; the formation
            ld [btl_fid], a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, B_FORM
            add hl, de
            ld de, bt_form
            ld bc, 16
            ld a, [bs_bk]
            call far_copy
            ld hl, bt_eid
            ld b, 9
            ld a, $FF
.ce:        ld [hl+], a
            dec b
            jr nz, .ce
            ld a, [bs_loc]
            ld [bt_eid], a
            ld a, [bs_rec + 1]
            ld [bt_egp], a
            ld a, [bs_rec + 2]
            cp 3
            jr nc, .t
            xor a                           ; (alone: slot 0 of a 9-small battle)
.t:         ld [bt_type], a
            ld hl, smap                     ; rows 0-11 empty
            ld b, 12
            xor a
            call fill32
            ld hl, sattr
            ld b, 12
            xor a
            call fill32
            call bs_hbt                     ; (its battle banks: the title has loaded no map, so
                                            ;   the switchable ones (pg.s pg_lcd) were not set)
            ld a, BTL_BANK
            ld hl, bt_enemy_gfx
            call bank_call
            ld a, BTL_BANK
            ld hl, bt_enemy_map
            call bank_call
            xor a                           ; (its tiles over $C0-$FF: no other inks)
            ld [alt_ok], a
            ld hl, $9120                    ; the tiles to $8920
            ld de, $8920
            ld bc, $6E0
            call memcpy
            call bs_wht
            ldh a, [is_cgb]
            and a
            jr nz, .pal
            ld a, COMMON                    ; DMG: the font back
            ld hl, C_FONTDMG + $120
            ld de, $9120
            ld bc, $6E0
            call far_copy
            jr .box
.pal:       ld a, $80 | 8                   ; CGB: BG palettes 1 / 2 the formation's
            call bcps_w
            ld a, [bt_form + 10]
            call bs_bp
            ld a, [bt_form + 11]
            call bs_bp
.box:       ld a, $FF                       ; the cells used: their box
            ld [bs_x0], a
            ld [bs_y0], a
            xor a
            ld [bs_x1], a
            ld [bs_y1], a
            ld c, 0
.r:         ld b, 0
.c:         call cell_addr
            ld a, [hl]
            and a
            jr z, .n
            ld a, [bs_x0]
            cp b
            jr c, .k1
            ld a, b
            ld [bs_x0], a
.k1:        ld a, [bs_y0]
            cp c
            jr c, .k2
            ld a, c
            ld [bs_y0], a
.k2:        ld a, b
            ld hl, bs_x1
            cp [hl]
            jr c, .k3
            ld [hl], a
.k3:        ld a, c
            ld hl, bs_y1
            cp [hl]
            jr c, .n
            ld [hl], a
.n:         inc b
            ld a, b
            cp 16
            jr c, .c
            inc c
            ld a, c
            cp 12
            jr c, .r
            ld a, [bs_x0]
            cp $FF
            jr z, .clr
            ld b, a
            ld a, [bs_x1]
            sub b
            inc a
            ld [bs_w], a
            ld a, [bs_y0]
            ld c, a
            ld a, [bs_y1]
            sub c
            inc a
            ld [bs_h], a
            ld de, BS_ART                   ; the box -> BS_ART (tile, attribute)
            ld a, [bs_h]
.cr:        push af
            push bc
            ld a, [bs_w]
.cc:        push af
            call cell_addr
            ld a, [hl]
            ld [de], a
            inc de
            inc h
            inc h
            inc h
            ld a, [hl]
            ld [de], a
            inc de
            inc b
            pop af
            dec a
            jr nz, .cc
            pop bc
            inc c
            pop af
            dec a
            jr nz, .cr
            call bs_ol                      ; (White windows: its black outline)
            call .clr
            ld a, [bs_aw]                   ; centred in the area
            ld hl, bs_w
            sub [hl]
            srl a
            ld hl, bs_ax
            add a, [hl]
            ld b, a
            ld a, [bs_ah]
            ld hl, bs_h
            sub [hl]
            srl a
            ld hl, bs_ay
            add a, [hl]
            ld c, a
            ld de, BS_ART
            ld a, [bs_h]
.wr:        push af
            push bc
            ld a, [bs_w]
.wc:        push af
            call cell_addr
            ld a, [de]                      ; tile: $12- -> + $80; else the black blank
            inc de
            cp $12
            jr c, .bl
            add a, $80
            ld [hl], a
            inc h
            inc h
            inc h
            ld a, [de]
            inc de
            cp 1
            jr z, .at
            cp 2
            jr z, .at
            ld a, 5                         ; (palette 0 / 3 cells: black)
.at:        ld [hl], a
            jr .wn
.bl:        inc de
            ld [hl], $20
            inc h
            inc h
            inc h
            ld [hl], BLK_ATTR
.wn:        inc b
            pop af
            dec a
            jr nz, .wc
            pop bc
            inc c
            pop af
            dec a
            jr nz, .wr
            ret
.clr:       ld hl, smap                     ; rows 0-11 blank again
            ld b, 12
            ld a, $20
            call fill32
            ld hl, sattr
            ld b, 12
            ld a, BLK_ATTR
            jp fill32
; battle palette A (4 NES colours, colour 0 the black) -> the next CGB BG palette
bs_bp:      ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, B_PALS
            add hl, de
            ld de, scr_buf
            ld bc, 4
            ld a, [bs_bk]
            call far_copy
            ld a, $0F
            ld [scr_buf], a
            ld hl, scr_buf
            ld b, 4
.c:         ld a, [hl+]
            push hl
            push bc
            and $3F
            ld l, a
            ld h, 0
            add hl, hl
            ld de, C_NESRGB
            add hl, de
            ld de, scr_buf + 28
            ld bc, 2
            ld a, COMMON
            call far_copy
            ld a, [scr_buf + 28]
            ld e, a
            ld a, [scr_buf + 29]
            ld d, a
            call cc_fix
            ld a, e
            call bcpd_w
            ld a, d
            call bcpd_w
            pop bc
            pop hl
            dec b
            jr nz, .c
            ret
; the picture's tiles ($8920, LCD off) on Options' White windows (DMG, not the SGB): scr_dmgp2's BGP
; shows value v as shade 3 - v, so the black battlefield (3) is the white window and the enemy's
; values 0 / 1 / 2 become 2 / 1 / 0: one shade darker than in battle, none lost in the white
; (a row's bits: lo kept, hi = not (lo xor hi))
bs_wht:     ldh a, [is_cgb]
            and a
            ret nz
            ld a, [sgb_on]
            and a
            ret nz
            ld a, [opt_dmgw]
            and a
            ret z
            ld hl, $8920
            ld bc, $6E0 / 2
.r:         ld a, [hl+]
            xor [hl]
            cpl
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .r
            ret

section bank 107, $5800                     ; (free space: the first section was full)
; ---- cart RAM: the met enemies (bs_load: into bs_bits; bs_mark: from a battle's bt_eid)
bs_on:      ld a, $0A
            ld [$0000], a
            ld a, 1
            ld [$4000], a
            ret
bs_off:     xor a
            ld [$0000], a
            ld [$4000], a
            ret
; Z if the record is whole (HL -> its check byte, C the sum)
bs_chk:     ld hl, BS_RAM
            ld a, [hl+]
            cp $42
            ret nz
            ld a, [hl+]
            cp $45
            ret nz
            ld b, 16
            ld c, $5A
.c:         ld a, [hl+]
            xor c
            ld c, a
            dec b
            jr nz, .c
            ld a, [hl]
            cp c
            ret
bs_load:    call bs_on
            call bs_chk
            ld hl, BS_RAM + 2
            ld de, bs_bits
            ld b, 16
            jr z, .c
            ld hl, bs_zero
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            jp bs_off
bs_zero:    db 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
bs_mark:    ldh a, [hbt_db]                 ; (the post-game's monsters: not FF1's ids: bs_mpg)
            cp BTL_DATA
            jp nz, bs_mpg
            ld de, bt_eid
bs_mk1:     call bs_on                      ; (DE: 9 of FF1's ids, $80 on: none)
            call bs_chk
            jr z, .ok
            ld hl, BS_RAM                   ; (none yet, or damaged: a new record)
            ld a, $42
            ld [hl+], a
            ld a, $45
            ld [hl+], a
            ld b, 17
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
.ok:        ld c, 9
.e:         ld a, [de]
            inc de
            cp $80
            jr nc, .n
            push bc
            ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and $0F
            add a, low(BS_RAM + 2)
            ld l, a
            ld h, high(BS_RAM)
            ld a, 1
            inc c
.s:         dec c
            jr z, .d
            add a, a
            jr .s
.d:         or [hl]
            ld [hl], a
            pop bc
.n:         dec c
            jr nz, .e
            call bs_chk
            ld [hl], c
            call cm_new                     ; (all 128: the completion record, once)
            jp bs_off

; ---- a save page from the builds whose sound variables ran into it ($D000-$D004, until
; 2026-11-24): the ship's and the airship's flags not 0 / 1 are mended (the ship: given if the
; pirates were fought, at FF1's starting place; the airship: not found), so an old save plays on
sv_fix:     call sc_apply                   ; (the Sound Test code played: this file gets it)
            ld a, [KN_MARK]                 ; (a file without the Konami Code: the LCD
            cp $A5                          ;   colours Default, the option hidden; owner,
            jr z, .k                        ;   2026-11-24)
            ld a, [opt_ccm]
            and a
            jr z, .k
            xor a
            ld [opt_ccm], a
            ld a, F3_BANK                   ; (the window colours made again for Default:
            ld hl, opt_wpal                 ;   win_pal held the mode the title used)
            call bank_call
.k:         ld a, [SV_SHIP]
            cp 2
            jr c, .air
            ld a, [game_flags + 4]          ; (Bikke's event flag: bit 1)
            rrca
            rrca
            and 1
            ld [SV_SHIP], a
            ld a, COMMON                    ; (the ship's place: the ROM's new-game page)
            ld hl, C_INITPG + 1
            ld de, SV_SHIP + 1
            ld bc, 2
            call far_copy
.air:       ld a, [SV_AIR]
            cp 2
            jp c, sv_chfix
            xor a
            ld [SV_AIR], a
            jp sv_chfix

section bank 0, $17B0
; the battle's enemies generated, then the met ones marked (bs_mark)
bs_seen0:   call bt_prep
            ld a, EXTRA_BANK
            ld hl, bs_mark
            jp bank_call

section bank 0, $17C0                       ; (moved from text.s: its section was full)
; the encounter transition (STAT mode 0 each line; A = hrx): the next line's SCX and SCY from
; the frame's tables (page hrx: SCX by line, page hrx + 1: SCY), indexed by the line itself, so
; nothing moves and a frame that takes longer only shows the same table again. Kept short:
; ~47 cycles a line (the plain Game Boy took two frames a step with the pointer version)
stat_rx:    push hl
            ld h, a
            ldh a, [rLY]
            inc a
            ld l, a
            ld a, [hl]
            ldh [rSCX], a
            inc h
            ld a, [hl]
            ldh [rSCY], a
            pop hl
            pop af
            reti

section wram, $C996
ex_cur:     ds 1
st_i:       ds 1

section wram, $CF77                         ; (free fixed RAM)
np_last:    ds 1                            ; name entry: the last preset shown

section bank 107, $7E00                     ; (free space)
; ---- the Sound Test code (owner, 2026-11-25): songs 1 9 9 2 1 1 2 4 played in a row arm it; the
; next save loaded (a file or the suspend point) gets SC_MARK (and the Konami Code's KN_MARK)
sc_seq:     db 1, 9, 9, 2, 1, 1, 2, 4
sc_feed:    ld a, [st_i]                    ; B = the song's number (1-24)
            inc a
            ld b, a
            ld a, [st_cq]
            ld e, a
            ld d, 0
            ld hl, sc_seq
            add hl, de
            ld a, b
            cp [hl]
            jr nz, .miss
            inc e
            ld a, e
            cp 8
            jr c, .st
            ld a, $5A
            ld [sc_arm], a
            ld a, SFX_MAGIC
            ld [sfx_req], a
            ld e, 0
.st:        ld a, e
            ld [st_cq], a
            ret
.miss:      ld a, b                         ; (a song off the code: from the start; song 1
            cp 1                            ;   begins it again)
            ld a, 0
            jr nz, .z
            inc a
.z:         ld [st_cq], a
            ret
sc_apply:   ld a, [sc_arm]
            cp $5A
            ret nz
            xor a
            ld [sc_arm], a
            ld a, $A5
            ld [KN_MARK], a
            ld a, $5A
            ld [SC_MARK], a
            ret

; the list's 13 rows (screen rows 4-16) to VRAM again, the hand kept meanwhile: into the
; BG map not shown, which is then shown in one V-Blank (LCDC bit 3), so no frame shows a list
; half old, half new (owner, 2026-11-25: a row kept its old number for a frame)
bs_upd:     call bs_done                    ; (a scroll still going up: finished first)
            call alt_upd
            ld a, [bs_vis]
            xor 1
            ld b, 4                         ; (rows 4-16; the first time into $9C00, all 18)
            jr z, .t
            ld a, [bs_ini]
            and a
            jr nz, .s
            ld b, 0
.s:         ld a, 4
.t:         ld [sf_mx], a
            ld a, 1
            ld [bs_pend], a
            ld [sf_hk], a
            ld a, b
            ld [sf_row], a
            ret
; the hidden map complete: shown from this V-Blank (the next, if this one is too far on)
bs_flip:    ld a, [bs_pend]
            and a
            ret z
            ld a, [sf_row]
            cp 18
            ret c
.w:         di
            ldh a, [rLY]
            sub 144
            cp 8
            jr c, .f
            ei
            call wait_vbl
            jr .w
.f:         ldh a, [rLCDC]
            xor $08
            ldh [rLCDC], a
            ld hl, ly_base                  ; (the menus' line list and the dialogue line write
            ld a, [hl]                      ;   these each frame: the plain Game Boy's windows)
            xor $08
            ld [hl], a
            ld hl, lcdc_on
            ld a, [hl]
            xor $08
            ld [hl], a
            ei
            ld a, [bs_vis]
            xor 1
            ld [bs_vis], a
            jr z, .z
            ld [bs_ini], a
.z:         xor a
            ld [bs_pend], a
            ld [sf_mx], a
            ret
; leaving the list: $9800 shown again (the other screens know only it)
bs_home:    call bs_done
            ld a, [bs_vis]
            and a
            ret z
            call bs_upd
            jr bs_done
; a scroll in flight finished and shown
bs_done:    ld a, [bs_pend]
            and a
            ret z
            call wait_vbl
            call sf_step                    ; (the rows go up here too: B after an odd number of
            call bs_flip                    ;   scrolls waited forever for them; found 2026-11-29)
            jr bs_done

section wram, $DA8E
sf_mx:      ds 1                            ; sf_one's map: 0 $9800, 4 $9C00 (the Bestiary)
bs_vis:     ds 1                            ; the Bestiary's list: 1 while $9C00 is shown
bs_ini:     ds 1                            ; 1 once $9C00 holds the whole screen
bs_pend:    ds 1                            ; 1 while the hidden map's rows go up

section bank 107, $7671                     ; (free space)
; the members' records from the builds before 2026-11-27 (owner: "correct older saves silently"):
; a lost pointer in battle wrote a spell's data into a record (status $6F, HP $1940 = 6464 over
; a max of 999), so the member stood "dead" with HP. The save's status is a value 0-3 (fine,
; dead, stone, poison): above 3 it is battle data left over, made fine (or dead at 0 HP). HP
; over the maximum is impossible: set to the maximum, and a "dead" mark with it came from the
; same write: the member alive again. (Dead with HP up to the maximum stays: a death spell
; leaves HP so.)
sv_chfix:   ld hl, ch_stats + CH_AIL
.m:         ld a, l                         ; DE = HP, BC = max HP
            add a, CH_HP - CH_AIL
            ld e, a
            ld d, h
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a                         ; (BC = HP for the moment)
            ld a, [hl]
            cp 4
            jr c, .hp
            ld a, b                         ; status above 3: fine, or dead at 0 HP
            or c
            ld a, 0
            jr nz, .s
            inc a
.s:         ld [hl], a
.hp:        inc e                           ; DE -> max HP
            ld a, [de]
            sub c
            inc e
            ld a, [de]
            sbc a, b                        ; max - HP: borrow if HP > max
            jr nc, .n
            dec e                           ; HP = max
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            dec e
            dec e
            ld [de], a
            dec e
            ld a, c
            ld [de], a
            ld a, [hl]                      ; (dead with it: alive)
            cp 1
            jr nz, .n
            xor a
            ld [hl], a
.n:         ld a, l
            add a, $40
            ld l, a
            jr nc, .m                       ; (4 members: $D101, $41, $81, $C1)
            ret

section wram, $CCAC                         ; (free: rammap.py)
bs_tmp:     ds 9                            ; a post-game battle's enemies: their Bestiary bytes
bs_pg:      ds 1                            ; the Bestiary's page: 0 FF1's, 1 Dawn of Souls'
bs_n:       ds 1                            ; its entries (128 / BS_DN)
bs_loc:     ds 1                            ; the entry's id in its battle set
bs_bk:      ds 6                            ; its banks: data, domains, graphics, silhouettes, SGB; fy
bs_shr:     ds 1                            ; its shrine ($FF: FF1's)

section bank 107, $5200                     ; (free space)
; ---- the Bestiary's Dawn of Souls page (owner, 2026-11-29): the shrines' 50 new monsters and 17
; bosses, once one is met in battle; only with the user's Dawn of Souls ROM (build.py bs_dos: BS_DN),
; never part of FF1's 128 (the count, the completion). Seen bits in cart RAM bank 1 BS2_RAM; the
; entries drawn by the same screens from the battle set that has the monster (bs_dtab)
BS2_RAM    = $BFA0          ; "DS", 9 bytes (a bit per Dawn of Souls index), a check (xor, $5A)
DOS_ALL    = 67             ; (the indices: pgbattle.py dos_index; the page lists BS_DN of them)
bs_ff1b:    db BTL_DATA, BTL6_BANK, ENEMY_CHR, ESIL_BANK, SGB_BANK, $23
bs_dtl:     db "Dawn of Souls", 0
bs_of2:     db "/", $30 + BS_DN / 10, $30 + BS_DN % 10, 0
bs_dof:     ld hl, bs_of2
            ret
; the page bs_pg: its count, its bits, the hand on the first row
bs_page:    ld a, 128
            ld b, a
            ld a, [bs_pg]
            and a
            ld a, b
            jr z, .n
            ld a, BS_DN
.n:         ld [bs_n], a
            xor a
            ld [bs_cur], a
            ld [bs_top], a
            ld a, [bs_pg]
            and a
            jp z, bs_load
            call bs_on                      ; Dawn of Souls: 9 bytes, the rest 0
            ld hl, bs_bits
            ld b, 16
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            call bs_chk2
            jr nz, .x
            ld hl, BS2_RAM + 2
            ld de, bs_bits
            ld b, 9
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
.x:         jp bs_off
; SELECT on the list: the other page; Z if there is none (no Dawn of Souls ROM, or none met yet)
bs_other:   ld a, [bs_pg]
            and a
            jr nz, .ff
            ld a, BS_DN
            and a
            ret z
            ld a, 1
            ld [bs_pg], a
            call bs_page
            call bs_cnt
            ld a, e
            and a
            jr nz, .ok
            xor a                           ; (none met: FF1's page kept, where it was)
            ld [bs_pg], a
            ld a, [bs_cur]
            push af
            ld a, [bs_top]
            push af
            call bs_page
            pop af
            ld [bs_top], a
            pop af
            ld [bs_cur], a
            xor a
            ret
.ff:        xor a
            ld [bs_pg], a
            call bs_page
.ok:        ld a, SFX_MOVE
            ld [sfx_req], a
            or 1
            ret
; E = the bits set in bs_bits
bs_cnt:     ld hl, bs_bits
            ld c, 16
            ld e, 0
.b:         ld a, [hl+]
            ld b, 8
.i:         rrca
            jr nc, .n
            inc e
.n:         dec b
            jr nz, .i
            dec c
            jr nz, .b
            ret
; entry A of the page -> bs_loc, bs_bk, bs_shr (A kept)
bs_sel:     push af
            ld b, a
            ld a, [bs_pg]
            and a
            jr nz, .d
            ld a, b
            ld [bs_loc], a
            ld a, $FF
            ld [bs_shr], a
            ld hl, bs_ff1b
            ld de, bs_bk
            ld bc, 6
            call memcpy
            pop af
            ret
.d:         ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, bs_dtab
            add hl, de
            ld a, [hl]                      ; data (and domains), graphics, silhouettes, SGB
            ld [bs_bk + 1], a
            ld de, bs_bk
            ld bc, 1
            call memcpy
            inc de
            ld bc, 3
            call memcpy
            ld a, [hl+]
            ld [bs_loc], a
            ld a, [hl+]
            ld [bs_bk + 5], a
            ld a, [hl]
            ld [bs_shr], a
            pop af
            ret
; the page's row A -> A = its seen bit (Dawn of Souls: the record's bit index)
bs_bit:     ld b, a
            ld a, [bs_pg]
            and a
            ld a, b
            ret z
            ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, bs_dtab + 7
            add hl, de
            ld a, [hl]
            ret
; the battle's switchable banks from bs_bk (bs_ff1: FF1's, as the field sets them; pg.s pg_lcd)
bs_ff1:     ld hl, bs_ff1b
            jr bs_hb
bs_hbt:     ld hl, bs_bk
bs_hb:      ld a, [hl+]
            ldh [hbt_db], a
            ld a, [hl+]
            ldh [hbt_dom], a
            ld a, [hl+]
            ldh [hbt_cb], a
            ld a, [hl+]
            ldh [hbt_sb], a
            ld a, [hl+]
            ldh [hbt_sgb], a
            ld a, [hl]
            ldh [hbt_fy], a
            ret
; Z if the Dawn of Souls record is whole (HL -> its check byte, C the sum)
bs_chk2:    ld hl, BS2_RAM
            ld a, [hl+]
            cp $44
            ret nz
            ld a, [hl+]
            cp $53
            ret nz
            ld b, 9
            ld c, $5A
.c:         ld a, [hl+]
            xor c
            ld c, a
            dec b
            jr nz, .c
            ld a, [hl]
            cp c
            ret
; a post-game battle's enemies marked: each one's byte in its set's table (pgbattle.py: a Dawn of
; Souls index, or $80 + FF1's id for FF1's monsters met there)
bs_mpg:     ld hl, bt_eid
            ld de, bs_tmp
            ld c, 9
.g:         ld a, [hl+]
            push hl
            push de
            push bc
            cp $40
            jr c, .r
            pop bc
            pop de
            ld a, $FF
            ld [de], a
            jr .nx
.r:         ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld bc, BS_TAB + 3
            add hl, bc
            ld bc, 1
            ldh a, [hbt_db]
            call far_copy
            pop bc
            pop de
.nx:        inc de
            pop hl
            dec c
            jr nz, .g
            call bs_on                      ; the Dawn of Souls ones
            call bs_chk2
            jr z, .ok
            ld hl, BS2_RAM                  ; (none yet, or damaged: a new record)
            ld a, $44
            ld [hl+], a
            ld a, $53
            ld [hl+], a
            ld b, 10
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
.ok:        ld de, bs_tmp
            ld c, 9
.e:         ld a, [de]
            cp BS_DN
            jr nc, .n
            push bc
            ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and $1F
            add a, low(BS2_RAM + 2)
            ld l, a
            ld h, high(BS2_RAM)
            ld a, 1
            inc c
.s:         dec c
            jr z, .d
            add a, a
            jr .s
.d:         or [hl]
            ld [hl], a
            pop bc
.n:         ld a, [de]                      ; (then FF1's: $80 + id -> id, others none)
            cp $FF
            jr z, .f
            cp $80
            jr nc, .f1
            ld a, $FF
            jr .f
.f1:        and $7F
.f:         ld [de], a
            inc de
            dec c
            jr nz, .e
            call bs_chk2
            ld [hl], c
            call bs_off
            ld de, bs_tmp                   ; FF1's monsters met in a shrine: FF1's page
            jp bs_mk1

section bank 107, $5600                     ; (free space)
; ---- the detail page (owner, 2026-11-29): its spells, special attacks, what its attack inflicts,
; where it is met (bestiary.py: laid out at build time in bank BSD_BANK); left / right the next met
; one, A back to the entry (NC), B to the list (C)
BSD_MAX    = 320
bs_detail:  jp bs_detail2                    ; (the pages: bank 107 $60C9)
; the next met one in direction B (1 / $FF; wraps) -> bs_cur, NZ; Z if none other
bs_next:    ld a, [bs_n]
            dec a
            ld c, a
            ld a, [bs_cur]
.nx:        add a, b
            cp $FF
            jr nz, .n0
            ld a, [bs_n]
            dec a
.n0:        ld hl, bs_n
            cp [hl]
            jr c, .n1
            xor a
.n1:        push af
            push bc
            call bs_seen
            pop bc
            jr nz, .f
            pop af
            dec c
            jr nz, .nx
            xor a
            ret
.f:         pop af
            ld [bs_cur], a
            or 1
            ret

section wram, $CC8C                         ; (free: rammap.py)
cf_frm:     ds 1                            ; 1 while the certificate shows (its gold frame)
ex_n:       ds 1                            ; the Extras list's rows
cf_ok:      ds 1                            ; the completion record is whole
section wram, $CCBF
gs_on:      ds 1                            ; the Gold windows style (gs_load)

section bank 107, $5A00                     ; (free space)
; ---- the Extras list (owner, 2026-11-29: the Bestiary's rewards): Sound Test, Bestiary, then the
; Certificate once the Bestiary holds all 128 (cf_ok), the Arena once a save file is good and a monster is
; met (ar_avail), the Boss Rush once a save file is good and Chaos is met (br_avail; BX6: ar_*)
EX_IDS     = 5
ex_menu2:   xor a
            ld [ex_cur], a
.re:        call cf_load
            call scr_open
            ld bc, $0000
            ld de, $1403
            call scr_win
            ld bc, $0101
            ld hl, ex_title
            call pen_at
            call pen_str
            ld bc, $0003
            ld de, $140F
            call scr_win
            ld c, 0                         ; C = the id, B = the row
            ld b, 0
.d:         push bc
            ld a, c
            call ex_avail
            pop bc
            jr z, .dn
            push bc
            ld a, b                         ; the label at (4, 5 + 2 row)
            add a, a
            add a, 5
            ld c, a
            ld b, 4
            call pen_at
            pop bc
            push bc
            ld l, c
            ld h, 0
            add hl, hl
            ld de, ex_lab
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call pen_str
            pop bc
            inc b
.dn:        inc c
            ld a, c
            cp EX_IDS
            jr c, .d
            ld a, b
            ld [ex_n], a
            ld a, [ex_cur]                  ; (a row gone since: the first)
            cp b
            jr c, .sh
            xor a
            ld [ex_cur], a
.sh:        call scr_show
.l:         ld a, [ex_cur]                  ; the hand at row 5 + 2 n
            add a, a
            add a, 5
            ld c, a
            ld b, 4
            call cur_txt
            call scr_frame
            ldh a, [pad_new]
            bit 1, a
            ret nz
            bit 0, a
            jr nz, .a
            ld hl, ex_n
            bit 7, a
            jr nz, .dw
            bit 6, a
            jr z, .l
            ld a, [ex_cur]
            and a
            jr nz, .u1
            ld a, [hl]
.u1:        dec a
            jr .st
.dw:        ld a, [ex_cur]
            inc a
            cp [hl]
            jr c, .st
            xor a
.st:        ld [ex_cur], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            jr .l
.a:         ld a, [ex_cur]                  ; the row's id
            ld b, a
            ld c, $FF
.f:         inc c
            push bc
            ld a, c
            call ex_avail
            pop bc
            jr z, .f
            ld a, b
            and a
            jr z, .go
            dec b
            jr .f
.go:        ld a, c
            and a
            jr nz, .g1
            call st_main
            jp .re
.g1:        dec a
            jr nz, .g2
            call bs_main
            jp .re
.g2:        dec a
            jr nz, .g3
            call cf_main
            jp .re
.g3:        dec a
            jr nz, .g4
            call ar_main
            jp .re
.g4:        call br_main
            jp .re
ex_lab:     dw ex_l0, ex_l1, ex_l2, ex_l3, ex_l4
ex_l2:      db "Certificate", 0
ex_l3:      db "Arena", 0
ex_l4:      db "Boss Rush", 0
; entry A shown? NZ if so
ex_avail:   cp 2
            jr c, .y
            jr z, .cf
            cp 3
            jp z, ar_avail
            jp br_avail
.cf:        ld a, [cf_ok]
            and a
            ret
.y:         or 1
            ret

; ---- the completion record (cart RAM bank 1 CM_RAM): "CM", the four names (6 letters), their
; classes, the play time (hours, minutes, seconds) when the 128th monster was met, a check (xor,
; $5A); made once, by the battle that completes the Bestiary (bs_mk1, cart RAM on)
CM_RAM     = $BFB0
CM_LEN     = 31             ; (names 24, classes 4, time 3)
GS_RAM     = $BFD8          ; the Gold windows: "GS", the flag, the flag xor $A5
CF_REC     = bt_stage       ; the record's copy (34)
CF_TILE    = bt_stage + 48  ; a tile to print (16)
CF_SUM     = bt_stage + 64  ; the printer's packet sum (2)
CF_AL      = bt_stage + 66  ; its answers: alive, status
CF_ST      = bt_stage + 67
CF_SEEN    = bt_stage + 68
CF_DOS     = bt_stage + 69  ; the Dawn of Souls ones met
CF_BAND    = bt_stage + 70  ; the band being sent
; Z if CM_RAM is whole (cart RAM on)
cm_chk:     ld hl, CM_RAM
            ld a, [hl+]
            cp $43
            ret nz
            ld a, [hl+]
            cp $4D
            ret nz
            ld b, CM_LEN
            ld c, $5A
.c:         ld a, [hl+]
            xor c
            ld c, a
            dec b
            jr nz, .c
            ld a, [hl]
            cp c
            ret
cm_new:     ld hl, BS_RAM + 2               ; all 128 met?
            ld b, 16
.a:         ld a, [hl+]
            inc a
            ret nz
            dec b
            jr nz, .a
            call cm_chk
            ret z
            ld hl, CM_RAM
            ld a, $43
            ld [hl+], a
            ld a, $4D
            ld [hl+], a
            ld de, ch_stats                 ; the names
.n:         push de
            inc de
            inc de
            ld b, 4
.n4:        ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .n4
            pop de
            push de
            ld a, e
            add a, CH_NAME2
            ld e, a
            ld a, [de]
            ld [hl+], a
            inc de
            ld a, [de]
            ld [hl+], a
            pop de
            ld a, e
            add a, $40
            ld e, a
            jr nc, .n
            ld de, ch_stats                 ; the classes
.k:         ld a, [de]
            ld [hl+], a
            ld a, e
            add a, $40
            ld e, a
            jr nc, .k
            ld a, [PT_SAVE + 3]             ; the play time
            ld [hl+], a
            ld a, [PT_SAVE + 2]
            ld [hl+], a
            ld a, [PT_SAVE + 1]
            ld [hl+], a
            call cm_chk
            ld [hl], c
            ret
; cf_ok, the record's copy (CF_REC), gs_on: from cart RAM
cf_load:    call bs_on
            call cm_chk
            ld a, 0
            jr nz, .s
            ld hl, CM_RAM
            ld de, CF_REC
            ld bc, 34
            call memcpy
            ld a, 1
.s:         ld [cf_ok], a
            call bs_off
            ld a, F3_BANK
            ld hl, gs_load
            jp bank_call

; ---- the certificate (owner, 2026-11-29): the Warriors who met all 128, the play time then, the
; Dawn of Souls ones met so far; in the ornate gold frame (cert.py); SELECT: the Gold windows style
; on / off for the whole game; A prints it on the Game Boy Printer (gp_*)
cf_main:    ld a, 1
            ld [cf_frm], a
            call cf_draw
.l:         call scr_frame
            ldh a, [pad_new]
            bit 1, a
            jr nz, .x
            bit 2, a
            jr nz, .sel
            bit 0, a
            jr z, .l
            call cf_print
            jr .l
.sel:       ld a, [gs_on]                   ; the style, kept in cart RAM
            xor 1
            ld [gs_on], a
            ld b, a
            call bs_on
            ld hl, GS_RAM
            ld a, $47
            ld [hl+], a
            ld a, $53
            ld [hl+], a
            ld a, b
            ld [hl+], a
            xor $A5
            ld [hl], a
            call bs_off
            ld a, SFX_MOVE
            ld [sfx_req], a
            call cf_gsrow
            ld a, 14
            ld [sf_row], a
            jr .l
.x:         xor a
            ld [cf_frm], a
            ld a, F3_BANK                   ; the window colours as the style says
            ld hl, opt_wpal
            call bank_call
            call scr_open                   ; (LCD off: the Color's frame tiles back)
            ldh a, [is_cgb]
            and a
            ret z
            ld a, 1
            ldh [rVBK], a
            ld hl, C_FONTCGB + $100
            ld de, $9100
            ld bc, 9 * 16
            ld a, COMMON
            call far_copy
            xor a
            ldh [rVBK], a
            ret
; the screen (LCD off from scr_open to scr_show: the frame tiles)
cf_draw:    ld a, F3_BANK                   ; (gold: cf_frm)
            ld hl, opt_wpal
            call bank_call
            call scr_open
            ldh a, [is_cgb]
            and a
            jr z, .d
            ld a, 1
            ldh [rVBK], a
            ld hl, gs_tcgb
            ld de, $9100
            ld bc, 9 * 16
            call memcpy
            xor a
            ldh [rVBK], a
.d:         ld bc, $0000                    ; (the plain Game Boy: scr_dmgp2 laid them)
            ld de, $1412
            call scr_win
            ld hl, cf_txt                   ; the fixed lines: column, row, text
.t:         ld a, [hl+]
            cp $FF
            jr z, .nm
            ld b, a
            ld a, [hl+]
            ld c, a
            push hl
            call pen_at
            pop hl
            call pen_str
            jr .t
.nm:        ld de, CF_REC + 2               ; the names: (3, 7) (11, 7) (3, 8) (11, 8)
            ld bc, $0307
            call cf_name
            ld bc, $0B07
            call cf_name
            ld bc, $0308
            call cf_name
            ld bc, $0B08
            call cf_name
            ld bc, $0C0C                    ; the play time h:mm at columns 12-16
            call pen_at
            ld a, [CF_REC + 30]
            ld b, 2
            call cf_dec
            ld a, $3A
            call pen_ch
            ld a, [CF_REC + 31]
            call cf_dd
            call cf_shr                     ; the Dawn of Souls ones (if any met)
            call cf_gsrow
            jp scr_show
; name (6 letters) at DE -> cell B, C; DE on
cf_name:    push de
            call pen_at
            pop de
            ld b, 6
.c:         ld a, [de]
            inc de
            push de
            push bc
            call pen_ch
            pop bc
            pop de
            dec b
            jr nz, .c
            ret
; A in B digits (leading blanks)
cf_dec:     push bc
            call nf_a
            pop bc
            jp pen_num
; A in 2 digits (00-59)
cf_dd:      ld c, $2F
.t:         inc c
            sub 10
            jr nc, .t
            add a, 10 + $30
            push af
            ld a, c
            call pen_ch
            pop af
            jp pen_ch
; row 13: "Shrines  nn/66" when Dawn of Souls ones were met
cf_shr:     ld a, BS_DN
            and a
            ret z
            call bs_on
            call bs_chk2
            ld e, 0
            jr nz, .z
            ld hl, BS2_RAM + 2
            ld c, 9
.b:         ld a, [hl+]
            ld b, 8
.i:         rrca
            jr nc, .n
            inc e
.n:         dec b
            jr nz, .i
            dec c
            jr nz, .b
.z:         call bs_off
            ld a, e
            ld [CF_DOS], a
            and a
            ret z
            ld bc, $020D
            call pen_at
            ld hl, cf_s3
            call pen_str
            ld bc, $0D0D
            call pen_at
            ld a, [CF_DOS]
            ld b, 2
            call cf_dec
            call bs_dof
            jp pen_str
; row 14: the Gold windows' state
cf_gsrow:   ld bc, $020E
            call pen_at
            ld hl, cf_g0
            call pen_str
            ld bc, $0F0E
            call pen_at
            ld hl, cf_off
            ld a, [gs_on]
            and a
            jr z, .w
            ld hl, cf_on
.w:         jp pen_str
cf_txt:     db 4, 1, "Certificate", 0
            db 2, 2, "of the Bestiary", 0
            db 1, 4, "This certifies the", 0
            db 1, 5, "Warriors of Light", 0
            db 1, 10, "met all 128 of the", 0
            db 1, 11, "world's monsters.", 0
            db 2, 12, "Play time", 0
            db 2, 15
cf_h1:      db "(SELECT Button) ", 0
            db 2, 16
cf_h2:      db "A Button: Print ", 0
            db $FF
cf_s3:      db "Shrines", 0
cf_g0:      db "Gold windows", 0
cf_off:     db "Off", 0
cf_on:      db "On ", 0
cf_m0:      db "Printing...     ", 0
cf_m1:      db "Printed.        ", 0
cf_m2:      db "Game Boy Printer", 0
cf_m3:      db "not connected.  ", 0
cf_m4:      db "error. Check it.", 0
cf_m5:      db "                ", 0

; ---- printing: rows 15-16 tell how it goes; the hints again after a button or 3 seconds
cf_print:   ld hl, cf_m0
            ld de, cf_m5
            call cf_msg
            call gp_run                     ; A: 0 printed, 1 no printer, 2 an error
            ld hl, cf_m1
            ld de, cf_m5
            and a
            jr z, .m
            ld hl, cf_m2
            ld de, cf_m3
            dec a
            jr z, .m
            ld de, cf_m4
.m:         call cf_msg
            ld b, 180
.w:         push bc
            call scr_frame
            pop bc
            ldh a, [pad_new]
            and $0F
            jr nz, .r
            dec b
            jr nz, .w
.r:         ld hl, cf_h1                    ; the hints again
            ld de, cf_h2
            jp cf_msg
; rows 15 (HL) and 16 (DE) from column 2, shown at once
cf_msg:     push de
            ld bc, $020F
            call pen_at
            call pen_str
            ld bc, $0210
            call pen_at
            pop hl
            call pen_str
            ld a, 15
            ld [sf_row], a
.w:         call scr_frame                  ; (the rows up before the printer takes the CPU)
            ld a, [sf_row]
            cp 18
            jr c, .w
            ret

; ---- the Game Boy Printer (the link port, its protocol: $88 $33, command, 0, length, data, sum,
; then two bytes back: alive $81, the status). The picture: the certificate's cells (rows 14-16:
; the hints, left blank) as tiles from the Color font's colour indices (the gold frame: cert.py),
; printed with palette $C8 (outside / inside / shadow white, band dark grey, line and letters
; black); 9 bands of 2 rows. On the Color the link port's clock at single speed (8192 Hz, as the
; printer expects): the speed switched for the print (gp_spd)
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
; band A (rows 2A, 2A + 1): 640 bytes; NZ if no printer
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
            call cell_addr
            ld a, [hl]
            ld e, a
            ld a, c                         ; (rows 14-16 inside: blank)
            cp 14
            jr c, .k
            cp 17
            jr nc, .k
            ld a, b
            and a
            jr z, .k
            cp 19
            jr z, .k
            ld e, $20
.k:         ld a, e
            sub $10                         ; the frame: the gold one
            cp 9
            jr nc, .f
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, gs_tcgb
            add hl, de
            ld de, CF_TILE
            ld bc, 16
            call memcpy
            jr .s
.f:         ld l, e                         ; the font (the Color's: colour indices)
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, C_FONTCGB
            add hl, de
            ld de, CF_TILE
            ld bc, 16
            ld a, COMMON
            call far_copy
.s:         ld hl, CF_TILE
            ld b, 16
.sb:        ld a, [hl+]
            push hl
            push bc
            call gp_ts
            pop bc
            pop hl
            dec b
            jr nz, .sb
            pop bc
            inc b
            ld a, b
            cp 20
            jr c, .cl
            ret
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
; a byte counted in the sum
gp_ts:      push af
            ld hl, CF_SUM
            add a, [hl]
            ld [hl+], a
            jr nc, .n
            inc [hl]
.n:         pop af
; a byte out, the printer's byte back (internal clock)
gp_tx:      ldh [rSB], a
            ld a, $81
            ldh [$FF02], a
.w:         ldh a, [$FF02]
            rlca
            jr c, .w
            ldh a, [rSB]
            ret
; the Color's speed switched (single <-> double): the link clock 8192 Hz for the printer; the
; music's timer reload as at boot for the new speed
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
            ldh [$FF4D], a
            stop
            nop
            ldh a, [$FF4D]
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

; ---- the plain Game Boy's screen shades (moved from bank 0), and the Gold windows' frame laid on
; a screen being opened (LCD off; the certificate always)
scr_dmgp2:  call .p
            jp wfr_set                      ; (the frame tiles for the window colour, gold)
.p:         ld a, [sgb_on]
            and a
            jr nz, .b
            ld a, [opt_dmgw]
            and a
            jr z, .b
            ld a, %00011011
            call bgp_w
            ld a, DMG_OBP                   ; (white windows: the hand / pictures with their
            jp obp0_w                       ;   black outline, not the black windows' pale set)
.b:         ld a, %11100100
            call bgp_w
            ld a, DMG_OBP_BLK
            jp obp0_w


section bank 107, $6400                     ; (free space)
; ---- the title once the Bestiary holds all 128 (owner, 2026-11-29): A = 1 (title.s draws Bestiary
; Complete at its top), and on the Super Game Boy the border in gold (LCD off: right after scr_open;
; the border's transfer uses VRAM $8000-$8FFF and the map: the hand's tiles loaded again); A = 0 if not
tm_draw:    call bs_on
            call cm_chk
            push af
            call bs_off
            pop af
            ld a, 0
            ret nz
            ld a, [sgb_on]
            and a
            jr z, .x
            ld a, [sgb_reg]
            cp 9
            jr z, .x
            ld a, SGB_BANK
            ld hl, sgb_gold
            call bank_call
            ld a, UI_GFX                    ; (the hand: scr_open's tiles again)
            ld hl, U_CURDMG
            ld de, $8000 + 16 * CUR_TILE
            ld bc, 64
            call far_copy
.x:         ld a, 1
            ret

section wram, $CC8F                         ; (free: rammap.py)
ar_on:      ds 1                            ; a battle of the Arena / the Boss Rush: no reward, no
                                            ;   game over, no ending
section wram, $CC9C                         ; (free: rammap.py)
ar_sel:     ds 1                            ; the Arena's pick from the Bestiary list (1: picked)
ar_mode:    ds 1                            ; the Bestiary list as the Arena's picker
br_k:       ds 1                            ; the Boss Rush: the fight
ar_pton:    ds 1                            ; pt_on kept

section bank 6, $6C60                       ; (free space)
; bt_victory's first call: in the Arena / the Boss Rush no reward (back to battle's end)
bt_vchk:    ld a, [ar_on]
            and a
            jp z, bt_msg_new
            pop hl
            ret

section bank 107, $6500                     ; (free space)
; ---- the Arena (owner, 2026-11-29: any save file's party against any monster met; nothing kept):
; a file (the file screen), then a monster from the Bestiary's list (both pages); each fight with
; the file's party as saved; won, lost or run: back to the list. No EXP, no Gil, no game over
ar_avail:   call ar_files
            ret z
            call bs_on                      ; (a monster met: FF1's or Dawn of Souls')
            call bs_chk
            jr nz, .d
            ld hl, BS_RAM + 2
            ld b, 16
.f:         ld a, [hl+]
            and a
            jr nz, .y
            dec b
            jr nz, .f
.d:         call bs_chk2
            jr nz, .n
            ld hl, BS2_RAM + 2
            ld b, 9
.g:         ld a, [hl+]
            and a
            jr nz, .y
            dec b
            jr nz, .g
.n:         call bs_off
            xor a
            ret
.y:         call bs_off
            or 1
            ret
; NZ if a save file is good (sv_slot kept)
ar_files:   ld a, [sv_slot]
            push af
            ld c, 0
.l:         ld a, c
            ld [sv_slot], a
            push bc
            call save_valid
            pop bc
            jr nc, .y
            inc c
            ld a, c
            cp 3
            jr c, .l
            pop af
            ld [sv_slot], a
            xor a
            ret
.y:         pop af
            ld [sv_slot], a
            or 1
            ret
ar_main:    call file_load                  ; the party (C: cancelled)
            jr c, ar_back
.l:         ld a, 1
            ld [ar_mode], a
            xor a
            ld [ar_sel], a
            call bs_main
            xor a
            ld [ar_mode], a
            ld a, [ar_sel]
            and a
            jr z, ar_back
            ld a, [bs_cur]                  ; its battle set and formation
            call bs_sel
            ld a, [bs_loc]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, BS_TAB
            add hl, de
            ld de, bs_rec
            ld bc, 4
            ld a, [bs_bk]
            call far_copy
            ld a, [bs_rec + 2]
            cp $FF
            jr z, .l
            call load_game                  ; (the file's party as saved, every fight)
            call bs_hbt
            ld a, [bs_rec]
            call ar_fight
            call ar_result
            jr .l
; back to the title: its colours, its music (the file's window colour was loaded with it)
ar_back:    call bs_ff1
            ld a, F3_BANK
            ld hl, ttl_wdef
            call bank_call
            ld a, TR_MINIMAP
            jp snd_track
; formation A with the party in RAM: A = 0 won (Chaos too: no ending), 1 lost, 2 ran
ar_fight:   ld [btl_fid], a
            ld a, 1
            ld [ar_on], a
            call fade_out
            call mmp_sync
            ld a, BTL_BANK
            ld hl, battle
            call bank_call
            xor a
            ld [ar_on], a
            ld a, [bt_result]
            dec a
            ret z
            dec a
            ld a, 1
            ret z
            inc a
            ret
; the outcome: a window, A / B on
ar_result:  push af
            call scr_open
            ld bc, $0006
            ld de, $1405
            call scr_win
            pop af
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, ar_msgs
            add hl, de
            ld a, [hl+]
            ld c, [hl]
            ld b, a                         ; (B: the column)
            inc hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld c, 8
            call pen_at
            pop hl
            call pen_str
            call scr_show
            ld a, TR_MINIMAP
            call snd_track
.k:         call scr_frame
            ldh a, [pad_new]
            and 3
            jr z, .k
            ret
ar_msgs:    db 6, 0                         ; (per outcome: the column, then the text)
            dw ar_won
            db 2, 0
            dw ar_lost
            db 6, 0
            dw ar_ran
ar_won:     db "Victory!", 0
ar_lost:    db "The party fell.", 0
ar_ran:     db "Escaped.", 0
; the Bestiary list's A: the entry, or (the Arena) the pick
bs_ent2:    ld a, [ar_mode]
            and a
            jp z, bs_entry
            ld a, 1
            ld [ar_sel], a
            pop hl                          ; (out of bs_main, as its B: the list left)
            jp bs_ff1

; ---- the Boss Rush (owner, 2026-11-29): the four Fiends, their second fights, then Chaos, one after
; another with a save file's party (no healing between); the time from the first fight to Chaos'
; end; the best kept in cart RAM BR_RAM ("BR", hours, minutes, seconds, a check)
BR_RAM     = $BFE0
BR_IDS:     db 119, 121, 123, 125, 120, 122, 124, 126, 127
br_avail:   call ar_files
            ret z
            call bs_on                      ; (Chaos met)
            call bs_chk
            ld a, 0
            jr nz, .x
            ld a, [BS_RAM + 2 + 15]
            and $80
.x:         push af
            call bs_off
            pop af
            ret
br_main:    call file_load
            jp c, ar_back
            ld a, [pt_on]                   ; the clock: the file's play time from 0 (only in RAM)
            ld [ar_pton], a
            xor a
            ld [br_k], a
            ld hl, PT_SAVE
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            inc a
            ld [pt_on], a
.f:         ld a, [br_k]                    ; the next fight: its monster's formation (FF1's)
            ld e, a
            ld d, 0
            ld hl, BR_IDS
            add hl, de
            ld a, [hl]
            ld [bs_cur], a
            xor a
            ld [bs_pg], a
            ld a, [bs_cur]
            call bs_sel
            ld a, [bs_loc]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, BS_TAB
            add hl, de
            ld de, bs_rec
            ld bc, 4
            ld a, BTL_DATA
            call far_copy
            call bs_hbt
            ld a, [bs_rec]
            call ar_fight
            and a
            jr nz, .lost
            ld hl, br_k
            inc [hl]
            ld a, [hl]
            cp 9
            jr c, .f
            xor a                           ; all nine: the time, the best
            ld [pt_on], a
            call br_best
            call scr_open
            ld bc, $0004
            ld de, $1409
            call scr_win
            ld bc, $0106
            call pen_at
            ld hl, br_done
            call pen_str
            ld bc, $0208
            call pen_at
            ld hl, br_tm
            call pen_str
            ld hl, PT_SAVE + 1
            call br_time
            ld bc, $020A
            call pen_at
            ld hl, br_bt
            call pen_str
            ld hl, CF_REC + 3               ; (br_best: the best, as kept)
            call br_time
            ld a, [CF_REC]
            and a
            jr z, .sh
            ld bc, $020B
            call pen_at
            ld hl, br_new
            call pen_str
.sh:        call scr_show
            ld a, TR_MINIMAP
            call snd_track
            jr .k
.lost:      ld a, [ar_pton]
            ld [pt_on], a
            ld a, 1
            call ar_result
            jp ar_back
.k:         call scr_frame
            ldh a, [pad_new]
            and 3
            jr z, .k
            ld a, [ar_pton]
            ld [pt_on], a
            jp ar_back
; the time at HL (seconds, minutes, hours) as h:mm:ss
br_time:    push hl
            inc hl
            inc hl
            ld a, [hl]
            ld b, 2
            call cf_dec
            ld a, $3A
            call pen_ch
            pop hl
            push hl
            inc hl
            ld a, [hl]
            call cf_dd
            ld a, $3A
            call pen_ch
            pop hl
            ld a, [hl]
            jp cf_dd
; the run's time (PT_SAVE + 1..3) against the best (BR_RAM); kept if better (or none yet); CF_REC:
; 1 if new, then the best (seconds, minutes, hours at CF_REC + 3)
br_best:    xor a
            ld [CF_REC], a
            call bs_on
            ld hl, BR_RAM
            ld a, [hl+]
            cp $42
            jr nz, .new
            ld a, [hl+]
            cp $52
            jr nz, .new
            ld a, [hl+]                     ; (hours, minutes, seconds)
            ld b, a
            xor [hl]
            inc hl
            ld c, a
            ld a, [hl+]
            xor c
            xor $5A
            cp [hl]
            jr nz, .new
            ld a, [PT_SAVE + 3]             ; better? (hours, then minutes, then seconds)
            cp b
            jr c, .new
            jr nz, .keep
            ld a, [BR_RAM + 3]
            ld c, a
            ld a, [PT_SAVE + 2]
            cp c
            jr c, .new
            jr nz, .keep
            ld a, [BR_RAM + 4]
            ld c, a
            ld a, [PT_SAVE + 1]
            cp c
            jr c, .new
            jr .keep
.new:       ld hl, BR_RAM
            ld a, $42
            ld [hl+], a
            ld a, $52
            ld [hl+], a
            ld a, [PT_SAVE + 3]
            ld [hl+], a
            ld b, a
            ld a, [PT_SAVE + 2]
            ld [hl+], a
            xor b
            ld b, a
            ld a, [PT_SAVE + 1]
            ld [hl+], a
            xor b
            xor $5A
            ld [hl], a
            ld a, 1
            ld [CF_REC], a
.keep:      ld a, [BR_RAM + 4]              ; the best -> CF_REC + 3 (seconds, minutes, hours)
            ld [CF_REC + 3], a
            ld a, [BR_RAM + 3]
            ld [CF_REC + 4], a
            ld a, [BR_RAM + 2]
            ld [CF_REC + 5], a
            jp bs_off
br_done:    db "Boss Rush cleared!", 0
br_tm:      db "Time    ", 0
br_bt:      db "Best    ", 0
br_new:     db "A new record!", 0

section bank 107, $6B00                     ; (free space)
; ---- the Collector's Ring (cert.py): once the Bestiary holds all 128 (CM_RAM) and no member has it, into a free
; armour slot with the greeter's words (A = 1: dlg_bank / dlg_ptr set); no room: his words about that (A = 1);
; else A = 0 (his FF1 words)
rg_talk:    ld a, [talk_id]                 ; (only the greeter has this kind)
            cp RING_OBJ
            ld a, 0
            ret nz
            call bs_on
            call cm_chk
            push af
            call bs_off
            pop af
            ld a, 0
            ret nz
            ld de, CF_TILE                  ; the armour slots' offsets (COMMON: FF1's 16)
            ld hl, C_WPNSLOT + 16
            ld bc, 16
            ld a, COMMON
            call far_copy
            ld hl, CF_TILE                  ; worn or carried already: his words
            ld c, 16
.o:         ld a, [hl+]
            ld e, a
            ld d, high(ch_stats)
            ld a, [de]
            and $7F
            cp RING_ID
            ld a, 0
            ret z
            dec c
            jr nz, .o
            ld hl, CF_TILE                  ; a free slot
            ld c, 16
.f:         ld a, [hl+]
            ld e, a
            ld d, high(ch_stats)
            ld a, [de]
            and a
            jr z, .g
            dec c
            jr nz, .f
            ld hl, rg_t2
            xor a
            jr .say
.g:         ld a, RING_ID
            ld [de], a
            ld hl, rg_t1
            ld a, 2                         ; (the jingle)
.say:       ld [dlgsfx], a
            ld a, EXTRA_BANK
            ld [dlg_bank], a
            ld a, l
            ld [dlg_ptr], a
            ld a, h
            ld [dlg_ptr + 1], a
            ld a, 1
            ret

; ---- an entry's pages (owner, 2026-12-02: FF3's Bestiary, docs/bestiary-strategy.md): its data pages
; (bestiary.py: attack, what it does on its turn with the chances and the order, where it is met; BSD_BANK,
; the Dawn of Souls page's in BSD_BANK2), then FF1's Strategy pages (strategy.py, in the small font). A or
; Right the next page, Left the one before; A on the last one or B: back to the entry
BD_PG      = bt_stage + 100 ; the page shown
BD_ND      = bt_stage + 101 ; data pages
BD_NS      = bt_stage + 102 ; Strategy pages
BD_X       = bt_stage + 103 ; the small font's pen (pixels)
BD_SB      = bt_stage + 104 ; the Strategy entry's bank
BD_TAB     = bt_stage + 105 ; the data entry: count, a pointer per page (17)
BD_STAB    = bt_stage + 122 ; the Strategy entry: count, a pointer per page (17)
BD_DB      = bt_stage + 140 ; the data entry's bank
BD_CNT     = bt_stage + 141 ; "n/m" (4)
SG_T0      = $92            ; the Strategy lines' tiles: 6 x 18 from $92 (the picture's, free here)

section bank 107, $60C9
bs_detail2: xor a
            ld [BD_PG], a
.pg:        call scr_open
            ld bc, $0000
            ld de, $1403
            call scr_win
            ld bc, $0101
            call pen_at
            ld a, [bs_cur]
            call bs_name
            ld hl, BS_NM
            call pen_str
            call bd_info
            ld a, [BD_ND]                   ; "n/m" at the header's right end (more than one page)
            ld b, a
            ld a, [BD_NS]
            add a, b
            cp 2
            jr c, .nc
            add a, $30
            ld [BD_CNT + 2], a
            ld a, $2F                       ; "/"
            ld [BD_CNT + 1], a
            ld a, [BD_PG]
            add a, $31
            ld [BD_CNT], a
            xor a
            ld [BD_CNT + 3], a
            ld bc, $1001
            call pen_at
            ld hl, BD_CNT
            call pen_str
.nc:        ld bc, $0003
            ld de, $140F
            call scr_win
            ld a, [BD_ND]
            ld b, a
            ld a, [BD_PG]
            cp b
            jr nc, .st
            add a, a                        ; a data page: its text (big font)
            ld e, a
            ld d, 0
            ld hl, BD_TAB + 1
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, BS_ART
            ld bc, BSD_MAX
            ld a, [BD_DB]
            call far_copy
            ld bc, $0104
            call pen_at
            ld hl, BS_ART
            call pen_str
            jr .sh
.st:        sub b
            call bd_strat
.sh:        call scr_show
.l:         call scr_frame
            ldh a, [pad_new]
            bit 1, a                        ; B: the entry
            jr nz, .x
            ld b, a
            ld a, [BD_ND]
            ld c, a
            ld a, [BD_NS]
            add a, c
            ld c, a                         ; C = the pages
            bit 0, b                        ; A: the next, after the last the entry
            jr nz, .nx
            bit 4, b                        ; Right: the next
            jr nz, .rt
            bit 5, b                        ; Left: the one before
            jr z, .l
            ld a, [BD_PG]
            and a
            jr z, .l
            dec a
            jr .go
.rt:        ld a, [BD_PG]
            inc a
            cp c
            jr nc, .l
            jr .go
.nx:        ld a, [BD_PG]
            inc a
            cp c
            jr nc, .x
.go:        ld [BD_PG], a
            jp .pg
.x:         and a                           ; (NC: the entry)
            ret
; the entry's page tables: data (BD_TAB, BD_ND), Strategy (BD_STAB, BD_NS; FF1's page only)
bd_info:    ld a, [bs_pg]
            and a
            ld a, BSD_BANK
            jr z, .b
            ld a, BSD_BANK2
.b:         ld [BD_DB], a
            ld a, [bs_cur]                  ; its index entry: bank, address
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4000
            add hl, de
            ld de, BD_TAB
            ld bc, 3
            ld a, [BD_DB]
            call far_copy
            ld a, [BD_TAB]
            ld [BD_DB], a
            ld a, [BD_TAB + 1]
            ld l, a
            ld a, [BD_TAB + 2]
            ld h, a
            ld de, BD_TAB
            ld bc, 17
            ld a, [BD_DB]
            call far_copy
            ld a, [BD_TAB]
            ld [BD_ND], a
            xor a
            ld [BD_NS], a
            ld a, [bs_pg]
            and a
            ret nz
            ld a, [bs_cur]                  ; Strategy: its index entry (bank, address; bank 0 none)
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4000
            add hl, de
            ld de, BD_STAB
            ld bc, 3
            ld a, STR_BANK0
            call far_copy
            ld a, [BD_STAB]
            and a
            ret z
            ld [BD_SB], a
            ld a, [BD_STAB + 1]
            ld l, a
            ld a, [BD_STAB + 2]
            ld h, a
            ld de, BD_STAB
            ld bc, 17
            ld a, [BD_SB]
            call far_copy
            ld a, [BD_STAB]
            ld [BD_NS], a
            ret
bd_stl:     db "Strategy", 0

section bank 107, $6C08
; Strategy page A: "Strategy", then its lines ($0A between, 0 at the end) in the small font, a line every
; other row from row 6 (tiles SG_T0 + 18 line; the LCD is off)
bd_strat:   add a, a
            ld e, a
            ld d, 0
            ld hl, BD_STAB + 1
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, BS_ART
            ld bc, BSD_MAX
            ld a, [BD_SB]
            call far_copy
            ld bc, $0104
            call pen_at
            ld hl, bd_stl
            call pen_str
            ld hl, BS_ART
            ld c, 0
.ln:        ld a, [hl]
            and a
            ret z
            push bc
            call sg_line
            pop bc
            push hl
            push bc
            ld a, c                         ; its tiles: SG_T0 + 18 C
            add a, a
            add a, a
            add a, a
            add a, c
            add a, a
            add a, SG_T0
            push af
            call sg_out
            pop af
            pop bc
            push bc
            push af
            ld a, c                         ; its cells: row 6 + 2 C, columns 1-18
            add a, a
            add a, 6
            ld c, a
            ld b, 1
            call cell_addr
            pop af
            ld b, 18
.cl:        ld [hl+], a
            inc a
            dec b
            jr nz, .cl
            pop bc
            pop hl
            inc c
            ld a, c
            cp 6
            jr c, .ln
            ret
; the line at HL into vw_buf (1 bit a pixel, 8 bytes a tile, 18 tiles) -> HL after it ($0A passed;
; at the page's end left on its 0). The battle's small font: a glyph's width + 1, a blank 3
sg_line:    push hl
            ld hl, vw_buf
            ld b, 18 * 8
            xor a
            ld [BD_X], a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            pop hl
.c:         ld a, [hl+]
            and a
            jr z, .end
            cp $0A
            ret z
            cp $20
            jr nz, .g
            ld a, [BD_X]
            add a, 3
            ld [BD_X], a
            jr .c
.g:         push hl
            dec a                           ; its glyph: sg_glyphs + 9 (code - 1)
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, sg_glyphs
            add hl, de
            ld a, [hl+]                     ; its width
            and a
            jr z, .nx
            push af
            ld a, [BD_X]
            and $F8
            ld e, a
            ld d, high(vw_buf)
            ld b, 8
.r:         ld a, [BD_X]
            and 7
            ld c, a
            push hl
            ld a, [hl]
            ld l, a
            ld h, 0
            ld a, c
            and a
            jr z, .ns
.sh:        srl l
            rr h
            dec c
            jr nz, .sh
.ns:        ld a, [de]
            or l
            ld [de], a
            ld a, e
            add a, 8
            ld c, a
            push de
            ld e, c
            ld a, [de]
            or h
            ld [de], a
            pop de
            inc e
            pop hl
            inc hl
            dec b
            jr nz, .r
            pop af
            inc a
            ld b, a
            ld a, [BD_X]
            add a, b
            ld [BD_X], a
.nx:        pop hl
            jr .c
.end:       dec hl
            ret
; vw_buf -> 18 tiles at tile A ($80-$FF: $8000 + 16 A) in the menu font's colours: DMG ink shade 0 on
; shade 3; the Color ink 3 on 2 with the letters' shadow (colour 0 below right of an ink pixel)
sg_out:     ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $8000
            add hl, de
            ld d, h
            ld e, l
            ldh a, [is_cgb]                 ; (the Color: VRAM bank 1, as the window cells' attribute)
            and a
            jr z, .b0
            ld a, 1
            ldh [rVBK], a
.b0:        ld hl, vw_buf
            ld b, 18 * 8
.p:         ld c, 0
            ld a, l
            and 7
            jr z, .s
            push hl
            dec l
            ld a, [hl]
            srl a
            ld c, a
            ld a, l
            cp 8
            jr c, .nl
            sub 8
            ld l, a
            ld a, [hl]
            rrca
            and $80
            or c
            ld c, a
.nl:        pop hl
.s:         ldh a, [is_cgb]
            and a
            jr z, .dmg
            ld a, [hl]
            ld [de], a
            inc de
            ld a, c
            cpl
            or [hl]
            ld [de], a
            inc de
            jr .n
.dmg:       ld a, [hl]
            cpl
            ld [de], a
            inc de
            ld [de], a
            inc de
.n:         inc l
            dec b
            jr nz, .p
            ldh a, [is_cgb]
            and a
            ret z
            xor a
            ldh [rVBK], a
            ret

section bank 107, $5630                     ; (free space)
; ---- the Bestiary code (owner, 2026-12-02): Up Up Up Down Down Down Left Left Left Right Right Right
; on the list marks every monster met: FF1's 128 and, with the Dawn of Souls ROM, the post-game's
; page; the completion record as the battle that meets the 128th makes it (cm_new: the party loaded,
; if any; none on the title's Extras: blank names). bs_flipk: bs_flip, then the watch
bs_kseq:    db $40, $40, $40, $80, $80, $80, $20, $20, $20, $10, $10, $10
bs_kfeed:   ldh a, [pad_new]
            and a
            jr z, .no
            ld b, a
            ld a, [bs_kc]
            ld e, a
            ld d, 0
            ld hl, bs_kseq
            add hl, de
            ld a, b
            cp [hl]
            jr nz, .miss
            inc e
            ld a, e
            ld [bs_kc], a
            cp 12
            jr z, .ok
.no:        xor a
            ret
.miss:      cp $40                          ; (a key off the code: from the start; an Up begins
            ld a, 0                         ;   it again, a fourth Up keeps the three)
            jr nz, .z
            ld a, e
            cp 3
            jr z, .z
            ld a, 1
.z:         ld [bs_kc], a
            xor a
            ret
.ok:        xor a
            ld [bs_kc], a
            call bs_kall
            ld a, SFX_MAGIC
            ld [sfx_req], a
            ld a, [bs_cur]                  ; the page's bits again, the hand kept; the list
            push af                         ;   drawn again (out of the caller: bs_main's .re)
            ld a, [bs_top]
            push af
            call bs_page
            pop af
            ld [bs_top], a
            pop af
            ld [bs_cur], a
            call bs_home
            xor a
            ld [sf_hk], a
            pop hl
            jp bs_main.re
bs_page0:   xor a
            ld [bs_kc], a
            jp bs_page
bs_flipk:   call bs_flip
            jp bs_kfeed
bs_kall:    call bs_on
            ld hl, BS_RAM                   ; FF1's 128
            ld a, $42
            ld [hl+], a
            ld a, $45
            ld [hl+], a
            ld b, 16
            ld a, $FF
.f:         ld [hl+], a
            dec b
            jr nz, .f
            call bs_chk
            ld [hl], c
            call cm_new                     ; (the completion record, once)
            ld hl, CM_RAM + 2               ; (no party loaded: the title's Extras; its names
            ld b, 24                        ;   blank, not code 0)
.nm:        ld a, [hl]
            and a
            jr nz, .nn
            ld [hl], $20
.nn:        inc hl
            dec b
            jr nz, .nm
            call cm_chk
            ld [hl], c
            ld a, BS_DN                     ; the Dawn of Souls page's BS_DN
            and a
            jr z, .x
            ld hl, BS2_RAM
            ld a, $44
            ld [hl+], a
            ld a, $53
            ld [hl+], a
            ld c, BS_DN
            ld b, 9
.d:         ld a, c
            cp 8
            jr c, .p
            sub 8
            ld c, a
            ld a, $FF
            jr .s
.p:         ld d, a                         ; (the last byte: its low C bits)
            inc d
            xor a
.pp:        dec d
            jr z, .s0
            scf
            rla
            jr .pp
.s0:        ld c, 0
.s:         ld [hl+], a
            dec b
            jr nz, .d
            call bs_chk2
            ld [hl], c
.x:         jp bs_off


section bank 107, $53E0                     ; (free space)
; ---- Options' White windows (plain Game Boy, not the SGB; owner, 2026-12-05): Z when they are off
wht_on:     ldh a, [is_cgb]
            and a
            jr nz, .n
            ld a, [sgb_on]
            and a
            jr nz, .n
            ld a, [opt_dmgw]
            and a
            ret
.n:         xor a
            ret

; the menus' frame tiles (font codes $10-$18 at $9100): the Gold windows' set or the font's; on White
; windows recoded so the inverted BGP shows them as on black windows (grey lines round a white one) with
; the black round them white (data v: 0 -> 3, 1 -> 2, 2 -> 1, 3 -> 3: lo = not lo or hi, hi = not hi
; or lo). Written whenever the colour is applied: LCD on (Config's Window), a byte at a time in mode 0 / 1
wfr_cur    = $C99F          ; what $9100 holds: bit 1 gold, bit 0 White (free byte, cleared at boot)
wfr_set:    ldh a, [is_cgb]
            and a
            ret nz
            call wht_on
            ld c, a
            ld a, [gs_on]
            ld hl, cf_frm
            or [hl]
            jr z, .g0
            ld a, 2
.g0:        or c
            ld hl, wfr_cur
            ld b, [hl]
            ld [hl], a
            ld c, a
            ldh a, [rLCDC]                  ; LCD off (a screen's font just loaded): always;
            bit 7, a                        ;   on: only a change
            jr z, .go
            ld a, c
            cp b
            ret z
.go:        ld b, 0
.t:         push bc
            ld a, [gs_on]
            ld hl, cf_frm
            or [hl]
            jr z, .f
            ld l, b                         ; gold: gs_tdmg + 16 n (this bank)
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, gs_tdmg
            add hl, de
            ld de, alt_buf
            ld bc, 16
            call memcpy
            jr .r
.f:         ld l, b                         ; the font's: C_FONTDMG + $100 + 16 n
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, C_FONTDMG + $100
            add hl, de
            ld de, alt_buf
            ld bc, 16
            ld a, COMMON
            call far_copy
.r:         call wht_on
            jr z, .w
            ld hl, alt_buf
            ld c, 8
.m:         ld a, [hl+]                     ; lo, hi -> not lo or hi, not hi or lo
            ld d, a
            ld e, [hl]
            cpl
            or e
            dec hl
            ld [hl+], a
            ld a, e
            cpl
            or d
            ld [hl+], a
            dec c
            jr nz, .m
.w:         pop bc
            push bc
            ld l, b                         ; -> $9100 + 16 n
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9100
            add hl, de
            ld d, h
            ld e, l
            ld hl, alt_buf
            ld c, 16
.b:         ld b, [hl]
            inc hl
            ldh a, [rLCDC]
            bit 7, a
            jr z, .o
            di
.s:         ldh a, [rSTAT]
            and 2
            jr nz, .s
            ld a, b
            ld [de], a
            ei
            jr .k
.o:         ld a, b
            ld [de], a
.k:         inc de
            dec c
            jr nz, .b
            pop bc
            inc b
            ld a, b
            cp 9
            jr c, .t
            ret

; load_map (LCD off): the map's font table to font_tbl; DMG: the font into the map's free tiles
; (icons $01-$1F, frame $10-$18, letters), then White windows' recoding (fm_wht)
font_map9:  ld a, [map_bank]
            ld hl, M_FONT
            ld de, font_tbl
            ld bc, 128
            call far_copy
            ldh a, [is_cgb]
            and a
            ret nz
            ldh a, [maptype]
            and a
            ret nz                          ; (the overworld shows no text box)
            ld c, $01
.l:         ld l, c                         ; tile for code C
            ld h, high(font_tbl)
            ld a, [hl]
            and a
            jr z, .n
            call tile_addr                  ; DE = VRAM of BG tile A
            ld a, c                         ; HL = C_FONTDMG + 16 code
            swap a
            ld l, a
            and $0F
            add a, high(C_FONTDMG)
            ld h, a
            ld a, l
            and $F0
            ld l, a
            push bc
            ld bc, 16
            ld a, COMMON
            call far_copy
            pop bc
.n:         inc c
            bit 7, c
            jr z, .l
; the field's text tiles (text.s font_map, LCD off: font_tbl's codes in the map's free tiles) on White
; windows: the identity BGP shows them as they are, so letters and icons inverted (dark on white), the
; frame's black (3) white, its grey and white lines kept
fm_wht:     call wht_on
            ret z
            ld c, $01
.l:         ld l, c
            ld h, high(font_tbl)
            ld a, [hl]
            and a
            jr z, .n
            call tile_addr                  ; DE = its VRAM
            ld h, d
            ld l, e
            ld b, 8
            ld a, c
            sub $10
            cp 9
            jr c, .fr
.x:         ld a, [hl]                      ; letters, icons: every value 3 - v
            cpl
            ld [hl+], a
            ld a, [hl]
            cpl
            ld [hl+], a
            dec b
            jr nz, .x
            jr .n
.fr:        ld a, [hl+]                     ; frame: 3 -> 0 (m = lo and hi off in both)
            ld d, a
            and [hl]
            cpl
            ld e, a
            ld a, [hl]
            and e
            ld [hl-], a
            ld a, d
            and e
            ld [hl+], a
            inc hl
            dec b
            jr nz, .fr
.n:         inc c
            bit 7, c
            jr z, .l
            ret

section bank 107, $7060                     ; (free space)
; ---- the Bestiary picture's 1-pixel black outline on White windows (owner, 2026-12-05: as the
; party's pictures have; LCD off, after bs_wht, BS_ART / bs_w x bs_h filled). An enemy pixel is a value
; other than 3 (the window); a window pixel next to one (left, right, above, below, also across
; cells) becomes 0 (black there); where the enemy meets the box's edge or a blank cell, whose tile is
; the font's and shared, its own edge pixels become black instead. Row by row: this row's masks from
; VRAM, the row above's bottom masks kept from before it was outlined, the row below's top masks read
; before it is (buffers in the field's metatile queue, unused here)
OL_M       = $C708          ; masks, 8 a column; columns -1 .. 16 ($C700-$C78F), 0 outside
OL_U       = $C800          ; the row above's bottom masks (16)
OL_D       = $C810          ; the row below's top masks
OL_T       = $C821          ; this row's tiles (0 blank), x -1 .. 16
OL_TU      = $C841          ; the row above's
OL_TD      = $C861          ; the row below's
ol_y       = $C880
ol_x       = $C881
ol_r       = $C882
ol_c       = $C883
ol_e       = $C884          ; bit 0 left, 1 right, 2 above, 3 below: no neighbour there
ol_p       = $C885          ; 2: the cell's tile in VRAM

bs_ol:      call wht_on
            ret z
            ld hl, OL_U
            ld b, 16
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld hl, OL_TU - 1
            ld b, 18
.z2:        ld [hl+], a
            dec b
            jr nz, .z2
            ld [ol_y], a
.row:       ld a, [ol_y]
            ld de, OL_T
            call ol_tl
            ld a, [ol_y]
            inc a
            ld de, OL_TD
            call ol_tl
            ld hl, OL_M - 8
            ld b, 18 * 8
            xor a
.z3:        ld [hl+], a
            dec b
            jr nz, .z3
            ld de, OL_T                     ; this row's masks
            ld hl, OL_M
            ld a, [bs_w]
            ld b, a
.lm:        ld a, [de]
            inc de
            push bc
            ld c, 0
.lr:        push af
            call ol_mk
            ld [hl+], a
            pop af
            inc c
            bit 3, c
            jr z, .lr
            pop bc
            dec b
            jr nz, .lm
            ld de, OL_TD                    ; the row below's top masks
            ld hl, OL_D
            ld a, [bs_w]
            ld b, a
.ld:        ld a, [de]
            inc de
            push bc
            ld c, 0
            call ol_mk
            pop bc
            ld [hl+], a
            dec b
            jr nz, .ld
            xor a
            ld [ol_x], a
.cx:        ld a, [ol_x]
            ld e, a
            ld d, 0
            ld hl, OL_T
            add hl, de
            ld a, [hl]
            and a
            jr z, .nx
            push hl
            ld l, a                         ; tile t: $8800 + 16 t
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $8800
            add hl, de
            ld a, l
            ld [ol_p], a
            ld a, h
            ld [ol_p + 1], a
            pop hl
            ld c, 0
            dec hl
            ld a, [hl]
            and a
            jr nz, .f1
            set 0, c
.f1:        inc hl
            inc hl
            ld a, [hl]
            and a
            jr nz, .f2
            set 1, c
.f2:        ld de, OL_TU - OL_T - 1
            add hl, de
            ld a, [hl]
            and a
            jr nz, .f3
            set 2, c
.f3:        ld de, OL_TD - OL_TU
            add hl, de
            ld a, [hl]
            and a
            jr nz, .f4
            set 3, c
.f4:        ld a, c
            ld [ol_e], a
            call ol_cell
.nx:        ld a, [ol_x]
            inc a
            ld [ol_x], a
            ld hl, bs_w
            cp [hl]
            jr c, .cx
            ld hl, OL_M + 7                 ; the next row's "above": these, unoutlined
            ld de, OL_U
            ld b, 16
.cu:        ld a, [hl]
            ld [de], a
            inc de
            ld a, l
            add a, 8
            ld l, a
            jr nc, .cu2
            inc h
.cu2:       dec b
            jr nz, .cu
            ld hl, OL_T - 1
            ld de, OL_TU - 1
            ld b, 18
.ct:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .ct
            ld a, [ol_y]
            inc a
            ld [ol_y], a
            ld hl, bs_h
            cp [hl]
            jp c, .row
            ret

section bank 107, $7260                     ; (free space)
; row A's tiles -> DE (x 0 ..; 0 for a blank, and outside the box; DE - 1 .. DE + 16 cleared first)
ol_tl:      push af
            ld h, d
            ld l, e
            dec hl
            ld b, 18
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            pop af
            ld hl, bs_h
            cp [hl]
            ret nc
            ld b, a
            inc b
            ld hl, BS_ART
            ld a, [bs_w]
            add a, a
            ld c, a
.m:         dec b
            jr z, .g
            ld a, l
            add a, c
            ld l, a
            jr nc, .m
            inc h
            jr .m
.g:         ld a, [bs_w]
            ld b, a
.x:         ld a, [hl+]
            inc hl
            cp $12
            jr nc, .k
            xor a
.k:         ld [de], a
            inc de
            dec b
            jr nz, .x
            ret

; A = tile (0: none), C = row -> A = its enemy mask (1: a value other than 3)
ol_mk:      and a
            ret z
            push hl
            push de
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $8800
            add hl, de
            ld a, c
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl+]
            and [hl]
            cpl
            pop de
            pop hl
            ret

; the cell [ol_x] of this row: its 8 rows outlined in VRAM (ol_p)
ol_cell:    ld a, [ol_x]
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld hl, OL_M
            add hl, de
            xor a
            ld [ol_r], a
.r:         ld a, [hl]
            ld [ol_c], a
            ld b, a                         ; left and right within the cell
            srl b
            add a, a
            or b
            ld b, a
            push hl
            ld de, $FFF8                    ; the cell to the left: its bit 0 next to bit 7
            add hl, de
            ld a, [hl]
            rrca
            and $80
            or b
            ld b, a
            ld de, 16                       ; to the right: its bit 7 next to bit 0
            add hl, de
            ld a, [hl]
            rlca
            and 1
            or b
            ld b, a
            pop hl
            ld a, [ol_r]                    ; above
            and a
            jr nz, .u1
            push hl
            ld a, [ol_x]
            ld e, a
            ld d, 0
            ld hl, OL_U
            add hl, de
            ld a, [hl]
            pop hl
            jr .u2
.u1:        dec hl
            ld a, [hl+]
.u2:        or b
            ld b, a
            ld a, [ol_r]                    ; below
            cp 7
            jr nz, .d1
            push hl
            ld a, [ol_x]
            ld e, a
            ld d, 0
            ld hl, OL_D
            add hl, de
            ld a, [hl]
            pop hl
            jr .d2
.d1:        inc hl
            ld a, [hl-]
.d2:        or b
            ld b, a
            ld a, [ol_c]
            cpl
            and b
            ld b, a                         ; B: window pixels next to the enemy
            ld a, [ol_e]
            ld c, a
            bit 0, c
            jr z, .e1
            ld a, [ol_c]
            and $80
            or b
            ld b, a
.e1:        bit 1, c
            jr z, .e2
            ld a, [ol_c]
            and 1
            or b
            ld b, a
.e2:        ld a, [ol_r]
            and a
            jr nz, .e3
            bit 2, c
            jr z, .e3
            ld a, [ol_c]
            or b
            ld b, a
.e3:        ld a, [ol_r]
            cp 7
            jr nz, .e4
            bit 3, c
            jr z, .e4
            ld a, [ol_c]
            or b
            ld b, a
.e4:        push hl
            ld a, [ol_p]
            ld l, a
            ld a, [ol_p + 1]
            ld h, a
            ld a, [ol_r]
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld a, b                         ; those pixels 0
            cpl
            ld c, a
            ld a, [hl]
            and c
            ld [hl+], a
            ld a, [hl]
            and c
            ld [hl], a
            pop hl
            inc hl
            ld a, [ol_r]
            inc a
            ld [ol_r], a
            cp 8
            jp c, .r
            ret
