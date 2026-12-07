; ---- bst.s (bank CODE13, on the UI copy): Extras (owner, 2026-11-28: FF1's Sound Test and Bestiary in FF3) in the
; menus' UI. Extras: Sound Test, Bestiary. Sound Test: every one of FF3's 63 songs through the game's
; own driver (names: soundtest.py), left / right a song, A plays it, B back (the map's song again).
; Bestiary (FF1's): every monster a battle has shown (bs_mark, from the battle's monster set: cart
; RAM bank 0 $AE00, "BE", 32 bytes of bits, a check; the RAM on only around the copy); the list
; (numbers, the met ones' names), a page per monster: its battle picture as FF3 draws it (tiles,
; its two palettes by 2 x 2 blocks; bosses with their tilemaps: bestiary.py), LV, HP, EXP, Gil.
BS_N       = $E7                ; FF3's monsters $00-$E6 (bestiary.py N)
BS_AT      = $AE00              ; cart RAM bank 0: $42, $45, 32 bytes, their sum's complement
BS_SEEN    = $DFE0              ; WRAM 2: the bits while the Bestiary shows
BS_REC     = $D980              ; WRAM 2: the monster's BS_GFX record (32)
BS_ST      = $D9F0              ; WRAM 2: its BS_STAT record (8)
BS_ROWS    = 13
AR_TAB     = $7A00              ; BDATA_BANK: per monster the Arena's battle id, low byte then high bit
                                ;   ($FF none: build.py arena_table, arena.s)
EL_TILES   = $4300              ; STR_BANK0: the elements' glyphs (strategy.py), 7 x 2 tiles (8 x 16)
EL_PALS    = $43E0              ;   their OBJ palettes, 7 x 8

; ---- the battle (btl.s mon_set): the set's monsters marked as met
bs_mark:    call bx_on
            ld a, [BS_AT]
            cp $42
            jr nz, .new
            ld a, [BS_AT + 1]
            cp $45
            jr z, .ok
.new:       ld hl, BS_AT                    ; (none yet: empty)
            ld a, $42
            ld [hl+], a
            ld a, $45
            ld [hl+], a
            ld b, 33
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
.ok:        ld hl, W7 + $7D6B               ; the set's four monsters ($FF none)
            ld c, 4
.m:         ld a, [hl+]
            cp BS_N
            jr nc, .n
            push hl
            push bc
            call bs_bit
            ld a, [hl]
            or b
            ld [hl], a
            pop bc
            pop hl
.n:         dec c
            jr nz, .m
            ld hl, BS_AT + 2                ; the check
            ld b, 32
            xor a
.s:         add a, [hl]
            inc hl
            dec b
            jr nz, .s
            cpl
            ld [hl], a
            jp bx_off
; A = monster -> HL = its byte (cart RAM), B = its bit
bs_bit:     ld b, a
            srl a
            srl a
            srl a
            add a, low(BS_AT + 2)
            ld l, a
            ld h, high(BS_AT)
            ld a, b
            and 7
            ld b, 1
            jr z, .x
.l:         sla b
            dec a
            jr nz, .l
.x:         ret
; the bits -> BS_SEEN (none or damaged: all clear); bs_cnt = how many
bs_load:    ld hl, BS_SEEN
            ld b, 32
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            call bx_on
            ld a, [BS_AT]
            cp $42
            jr nz, .x
            ld a, [BS_AT + 1]
            cp $45
            jr nz, .x
            ld hl, BS_AT + 2
            ld b, 32
            xor a
.s:         add a, [hl]
            inc hl
            dec b
            jr nz, .s
            add a, [hl]
            inc a
            jr nz, .x
            ld hl, BS_AT + 2
            ld de, BS_SEEN
            ld bc, 32
            call memcpy
.x:         call bx_off
            xor a
            ld [bs_cnt], a
            ld c, 0
.k:         ld a, c
            call bs_seen
            jr z, .k1
            ld hl, bs_cnt
            inc [hl]
.k1:        inc c
            ld a, c
            cp BS_N
            jr nz, .k
            ret
; A = monster: NZ if met
bs_seen:    push bc
            ld b, a
            srl a
            srl a
            srl a
            add a, low(BS_SEEN)
            ld l, a
            ld h, high(BS_SEEN)
            ld a, b
            and 7
            ld b, [hl]
            inc a
.l:         rr b
            dec a
            jr nz, .l
            sbc a, a
            pop bc
            and a
            ret

; ---- Extras: Sound Test, Bestiary, then the Arena and the Boss Rush with FF1's conditions (arena.s;
; the title's Extras - the only way in: owner, 2026-12-02 - ttl.s)
xm_run:     xor a
            ld [xm_keep], a
.re:        call xm_rows
            ld a, [xm_keep]                 ; (the row last chosen - kept in bank 0: the file screen
            ld [xm_cur], a                  ;   and the battles use WRAM 2's bytes; a row gone
            ld hl, xm_n                     ;   since: the first)
            cp [hl]
            jr c, .r0
            xor a
            ld [xm_cur], a
.r0:        call xm_scr
            call u_flush
            call u_fadein
.l:         call .h
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .x
            bit 0, a
            jr nz, .a
            ld b, a
            and $C0
            jr z, .l
            ld hl, xm_n
            ld a, [xm_cur]
            bit 6, b
            jr z, .dn
            and a
            jr nz, .u1
            ld a, [hl]
.u1:        dec a
            jr .st
.dn:        inc a
            cp [hl]
            jr c, .st
            xor a
.st:        ld [xm_cur], a
            ld a, $98
            ld [S49], a
            jr .l
.a:         ld a, $85
            ld [S49], a
            call u_fadeout
            ld a, [xm_cur]
            ld [xm_keep], a
            ld a, [xm_cur]                  ; the row's id: 0 Sound Test, 1 Bestiary, 2 Arena,
            ld e, a                         ;   3 Boss Rush
            ld d, 0
            ld hl, xm_ids
            add hl, de
            ld a, [hl]
            and a
            jr nz, .g1
            call st_open
            jr .re
.g1:        dec a
            jr nz, .g2
            call bs_open
            jr .re
.g2:        dec a
            ld hl, ar_main
            jr z, .g3
            ld hl, br_main
.g3:        ld a, CODE15
            call far_call
            jp .re
.x:         ld a, $85
            ld [S49], a
            jp u_fadeout
.h:         ld a, [xm_cur]
            add a, a
            add a, 5
            ld c, a
            ld b, 3
            jp u_hand
; the rows (xm_n, xm_ids): Sound Test and Bestiary always; the Arena once a save file is good and a
; monster has been met, the Boss Rush once a file is good and the Cloud of Darkness ($E5) has been met
; (FF1's, tools/gbn/src/extras.s ar_avail / br_avail)
xm_rows:    xor a
            ld [xm_ids], a
            inc a
            ld [xm_ids + 1], a
            ld a, 2
            ld [xm_n], a
            ld c, 0                         ; a good file?
.f:         ld a, c
            ld [sv_cur], a
            push bc
            ld a, CODE1
            ld hl, svm_vf
            call far_call
            pop bc
            ld a, [u_eres]
            and a
            jr z, .ok
            inc c
            ld a, c
            cp 3
            jr nz, .f
            ret
.ok:        call bs_load                    ; (bs_cnt, BS_SEEN)
            ld a, [bs_cnt]
            and a
            ret z
            ld a, 2
            call .add
            ld a, $E5
            call bs_seen
            ret z
            ld a, 3
.add:       ld hl, xm_n
            ld e, [hl]
            inc [hl]
            ld d, 0
            ld hl, xm_ids
            add hl, de
            ld [hl], a
            ret
XM_LAB:     dw U_STT, U_BST, XM_ARN, XM_BRS
xm_scr:     call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1403
            call u_box
            ld bc, $0003
            ld de, $140F
            call u_box
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $0101
            ld hl, U_EXT
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            xor a
.r:         ld [bs_k], a
            ld e, a
            ld d, 0
            ld hl, xm_ids
            add hl, de
            ld a, [hl]
            add a, a
            ld e, a
            ld hl, XM_LAB
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bs_k]
            add a, a
            add a, 5
            ld c, a
            ld b, 3
            call u_text
            ld a, [bs_k]
            inc a
            ld hl, xm_n
            cp [hl]
            jr c, .r
            ld a, 1
            ld [uf_req], a
            ret

; the Sound Test code (owner, 2026-12-02, FF1's [45]): songs 1 9 9 2 1 1 2 4 played in a row arm it
; (sc_arm, kn.s: the next save loaded gets it); FF3's magic sound confirms
SC_SEQ:     db 1, 9, 9, 2, 1, 1, 2, 4
sc_feed:    ld a, [xm_song]                 ; B = the song's number (1-65)
            inc a
            ld b, a
            ld a, [sc_q]
            ld e, a
            ld d, 0
            ld hl, SC_SEQ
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
            ld a, $A3
            ld [S49], a
            ld e, 0
.st:        ld a, e
            ld [sc_q], a
            ret
.miss:      ld a, b                         ; (a song off the code: from the start; song 1 begins
            cp 1                            ;   it again)
            ld a, 0
            jr nz, .z
            inc a
.z:         ld [sc_q], a
            ret

; ---- the Sound Test: "Song", its number / 65, its name (Zophar's Domain's titles, up to 3 rows:
; soundtest.py); Now playing after A
st_open:    xor a                           ; (song 1: xm_song shares its byte with svm.s's SVB, the
            ld [xm_song], a                 ;   file screen's peek - it opened on a file's Gil + 1)
            call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1403
            call u_box
            ld bc, $0003
            ld de, $140F
            call u_box
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $0101
            ld hl, U_STT
            call u_text
            ld bc, $030B                    ; the hints
            ld hl, U_STH0
            call u_text
            ld bc, $030D
            ld hl, U_STH1
            call u_text
            ld bc, $030F
            ld hl, U_STH2
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld bc, $0305
            ld hl, U_SONG
            call u_text
            call .num
            call u_flush
            call u_fadein
.l:         ld bc, $0305
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .x
            bit 0, a
            jr nz, .play
            ld b, 1
            bit 4, a
            jr nz, .ch
            ld b, 64
            bit 5, a
            jr z, .l
.ch:        ld a, [xm_song]                 ; (wraps)
            add a, b
            cp 65
            jr c, .s
            sub 65
.s:         ld [xm_song], a
            ld a, $98
            ld [S49], a
            call .num
            call u_flush
            jr .l
.play:      ld a, [xm_song]
            call snd_song
            call sc_feed                    ; (the Sound Test code)
            ld a, 136                       ; "Now playing" (after the name: 80 + 5 + 3 x 16)
            ld [u_pool], a
            ld a, UP_YELLOW
            ld [u_pal], a
            ld bc, $0309                    ; (below the name's 3 rows)
            ld hl, U_NOWP
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            call u_flush
            jr .l
.x:         ld a, $85
            ld [S49], a
            call u_fadeout
            ld a, [S43]                     ; (the title's song again, Extras being on the title -
            cp 1                            ;   unless it is what plays: never restarted, owner)
            ret z
            ld a, 1
            jp snd_song
.num:       ld bc, $0306                    ; (the song's lines cleared)
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld b, 3
            inc c
            ld a, c
            cp 10
            jr nz, .cl
            ld bc, $0805
.c2:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .c2
            ld a, 80
            ld [u_pool], a
            ld a, [xm_song]                 ; "n / 65"
            inc a
            ld e, a
            ld d, 0
            call u_ntoa
            ld de, mn_buf
            call bx_cp
            ld a, $FF
            ld [de], a
            inc de
            ld a, $C7
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
            ld a, $86
            ld [de], a
            inc de
            ld a, $85
            ld [de], a
            inc de
            xor a
            ld [de], a
            ld bc, $1305
            ld hl, mn_buf
            call u_textr
            ld a, CODE10                    ; its name (CODE10: soundtest.py), its rows ({01}
            ld [u_fbk], a                   ;   between)
            ld a, [xm_song]
            ld hl, U_SONGN
            call u_fstrb
            ld c, 6
.nr:        push bc
            ld b, 3
            call u_text
            pop bc
            dec hl
            ld a, [hl+]
            inc c
            cp 1
            jr z, .nr
            ld a, 1
            ld [uf_req], a
            ret

; ---- the Bestiary: the list
bs_open:    call bs_load
            xor a
            ld [bs_cur], a
            ld [bs_top], a
            ld [kn_st], a                   ; (the Bestiary code from its start: bs_kfeed)
            ld a, [ar_mode]                 ; (the Arena's pick: the hand where it was - arena.s)
            and a
            jr z, .re
            ld a, [ar_cur]
            ld [bs_cur], a
            ld a, [ar_top]
            ld [bs_top], a
.re:        call bs_scr
            call u_flush
            call u_fadein
.l:         call .h
            call wait_vbl
            call u_keys
            call bs_kfeed
            jr nc, .k
            call bs_scr                     ; (the code: every monster met, the list again)
            call u_flush
            jr .l
.k:         ld a, [m_new]
            bit 1, a
            jr nz, .x
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [bs_cur]
            bit 6, b
            jr z, .d
            and a
            jr z, .l
            dec a
            jr .s
.d:         bit 7, b
            jr z, .lr
            inc a
            cp BS_N
            jr z, .l
            jr .s
.lr:        bit 4, b                        ; left / right: a page of 13
            jr z, .lf
            add a, BS_ROWS
            cp BS_N
            jr c, .s
            ld a, BS_N - 1
            jr .s
.lf:        bit 5, b
            jr z, .l
            sub BS_ROWS
            jr nc, .s
            xor a
.s:         ld [bs_cur], a
            ld a, $98
            ld [S49], a
            ld a, [bs_top]                  ; (the hand's row in view; scrolled: the rows again)
            ld c, a
            ld a, [bs_cur]
            cp c
            jr nc, .s1
            ld [bs_top], a
            jr .sc
.s1:        sub BS_ROWS - 1
            jr c, .l2
            cp c
            jr c, .l2
            jr z, .l2
            ld [bs_top], a
.sc:        call bs_rows
            call u_flush
.l2:        jp .l
.a:         ld a, [bs_cur]
            call bs_seen
            jr z, .no
            ld a, [ar_mode]
            and a
            jr z, .pg
            ld a, [bs_cur]                  ; the Arena: a monster FF3 has a battle for (arena.s
            ld l, a                         ;   AR_TAB; $FF: none)
            ld h, 0
            add hl, hl
            ld de, AR_TAB + 1
            add hl, de
            ld a, BDATA_BANK
            call rd_byte
            inc a
            jr z, .no
            ld a, [bs_cur]
            ld [ar_mon], a
            ld [ar_cur], a
            ld a, [bs_top]
            ld [ar_top], a
            ld a, 1
            ld [ar_sel], a
            ld a, $85
            ld [S49], a
            jp u_fadeout
.no:        ld a, $86
            ld [S49], a
            jp .l
.pg:        ld a, $85
            ld [S49], a
            call u_fadeout
            call bs_page
            call bs_dirty                   ; (its picture went into VRAM over the pool)
            jp .re
.x:         ld a, $85
            ld [S49], a
            jp u_fadeout
.h:         ld a, [bs_top]
            ld b, a
            ld a, [bs_cur]
            sub b
            add a, 4
            ld c, a
            ld b, 7
            jp u_hand
; the Bestiary code (owner, 2026-12-02): Up Up Up Down Down Down Left Left Left Right Right Right on the
; list marks every monster as met (cart RAM BS_AT, kept for all files; FF3's magic sound). m_new as the list
; should act on it (the last Right used up); carry once the code is complete (kn_st: the keys matched - free
; here, the Order screen's Konami Code sets it from its start too)
BS_CODE:    db $40, $40, $40, $80, $80, $80, $20, $20, $20, $10, $10, $10
bs_kfeed:   ld a, [m_new]
            and a
            ret z                           ; (carry clear)
            ld b, a
            ld a, [kn_st]
            ld e, a
            ld d, 0
            ld hl, BS_CODE
            add hl, de
            ld a, b
            cp [hl]
            jr nz, .miss
            inc e
            ld a, e
            ld [kn_st], a
            cp 12
            ccf
            ret nc                          ; (not yet: the key acts as usual)
            xor a
            ld [kn_st], a
            ld [m_new], a
            call bx_on                      ; all BS_N bits, the header and the check
            ld hl, BS_AT
            ld a, $42
            ld [hl+], a
            ld a, $45
            ld [hl+], a
            ld bc, $2000                    ; (B = 32 bytes, C = the bits still to set)
            ld c, BS_N
            ld d, 0                         ; (the sum)
.b:         ld a, c
            cp 8
            jr c, .part
            ld a, $FF
            jr .w
.part:      ld e, a                         ; (the last byte: its low C bits; then none)
            xor a
            inc e
            jr .pe
.pl:        scf
            rla
.pe:        dec e
            jr nz, .pl
.w:         ld [hl+], a
            add a, d
            ld d, a
            ld a, c
            sub 8
            jr nc, .c
            xor a
.c:         ld c, a
            dec b
            jr nz, .b
            ld a, d
            cpl
            ld [hl], a
            call bx_off
            call bs_load
            ld a, $A3
            ld [S49], a
            scf
            ret
.miss:      ld a, b                         ; (a key off the code: from the start; an Up begins it
            cp $40                          ;   again)
            ld a, 0
            jr nz, .z
            inc a
.z:         ld [kn_st], a
            and a                           ; (carry clear)
            ret

; every pool tile missing from both VRAM banks: the page's picture went straight into VRAM bank 1 ($8700
; on) over the pool, and tiles drawn again with the pixels U_BUF holds are not marked - the list came back
; with picture bits in a row's numbers and dashes
bs_dirty:   ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, UF_DBM                   ; (uflush.s UF_DB1, UF_DB0 = + $20)
            call .f
            ld hl, UF_DBM + $20
            call .f
            ld hl, hufl
            set 0, [hl]
            pop af
            ldh [rSVBK], a
            ret
.f:         ld b, 23
            ld a, $FF
.l:         ld [hl+], a
            dec b
            jr nz, .l
            ret
bs_scr:     call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1403
            call u_box
            ld bc, $0003
            ld de, $140F
            call u_box
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $0101
            ld hl, U_BST
            ld a, [ar_mode]                 ; (the Arena's pick: its name)
            and a
            jr z, .t
            ld hl, XM_ARN
.t:         call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [bs_cnt]                  ; met / all
            ld e, a
            ld d, 0
            call u_ntoa
            ld de, mn_buf
            call bx_cp
            ld a, $C7
            ld [de], a
            inc de
            push de
            ld de, BS_N
            call u_ntoa
            pop de
            call bx_cp
            xor a
            ld [de], a
            ld bc, $1301
            ld hl, mn_buf
            call u_textr
bs_rows:    xor a
.r:         ld [bs_k], a
            call bs_row
            ld a, [bs_k]
            inc a
            cp BS_ROWS
            jr nz, .r
            ld a, 1
            ld [uf_req], a
            ret
; row bs_k: number, name (met) or a dash (pool 12 + 12 k)
bs_row:     ld a, [bs_k]
            add a, 4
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
            ld a, [bs_k]
            ld b, a
            add a, a
            add a, b
            add a, a
            add a, a
            add a, 12
            ld [u_pool], a
            ld a, [bs_top]
            ld b, a
            ld a, [bs_k]
            add a, b
            ld [bs_m], a
            cp BS_N
            ret nc
            inc a
            ld e, a
            ld d, 0
            call u_ntoa
            ld a, UP_GREY
            ld [u_pal], a
            ld a, [bs_k]
            add a, 4
            ld c, a
            ld b, 4
            call u_textr
            ld a, [bs_m]
            call bs_seen
            ld hl, U_DASH
            jr z, .t
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [bs_m]
            ld hl, BS_NAME
            call u_fstr
.t:         ld a, [bs_k]                    ; (cell 7: the hand clear of the numbers)
            add a, 4
            ld c, a
            ld b, 7
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ret

; ---- a monster's page: left / right the next met one, B the list
bs_page:
.re:        call bs_pscr
            call u_flush
            call u_fadein
.l:         call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 0, a                        ; A: its Strategy pages (st_page)
            jr z, .nb
            call st_page
            jr c, .re
            jr .l
.nb:        and 2
            jr nz, .x
            ld a, [m_new]
            and $30
            jr z, .l
            ld b, 1
            bit 4, a
            jr nz, .n
            ld b, BS_N - 1
.n:         ld a, [bs_cur]                  ; the next met one that way
.f:         add a, b
            cp BS_N
            jr c, .f1
            sub BS_N
.f1:        ld c, a
            push bc
            call bs_seen
            pop bc
            ld a, c
            jr z, .f
            ld [bs_cur], a
            ld a, $98
            ld [S49], a
            call u_fadeout
            jr .re
.x:         ld a, $85
            ld [S49], a
            ld a, [bs_cur]                  ; (the list round it)
            ld [bs_top], a
            cp BS_N - BS_ROWS
            jr c, .t
            ld a, BS_N - BS_ROWS
            ld [bs_top], a
.t:         call u_fadeout
            jp u_mpal                       ; (the pool's tiles and pictures: the UI's again)
; ---- a monster's Strategy pages (owner, 2026-12-01: cour89.com's notes, translated, with this Game Pak's
; notes; laid out at build time: strategy.py): left / right turn the pages, A the next (on the last: back),
; B back; carry if shown (the monster's page drawn again). None: the page stays, the buzz
st_page:    ld a, [bs_cur]                  ; its entry: STR_BANK0 $4000 + 3 id (bank, address)
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4000
            add hl, de
            ld de, st_ent
            ld bc, 3
            ld a, STR_BANK0
            call rd_copy
            ld a, [st_ent]
            and a
            jr nz, .y
            ld a, $86
            ld [S49], a
            ret                             ; (NC)
.y:         ld hl, st_ent + 1               ; the page count
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [st_ent]
            call rd_byte
            ld [st_np], a
            ld a, $85
            ld [S49], a
            call u_fadeout
            call u_sv2                      ; their colours -> OBJ palettes 0-6
            ld hl, EL_PALS
            ld de, u_palt + 64
            ld bc, 56
            ld a, STR_BANK0
            call rd_copy
            call u_svr
            xor a
            ld [st_pg], a
.re:        call st_scr
            call u_flush
            call u_fadein
.l:         call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .x
            ld b, 1
            bit 0, a
            jr nz, .nx
            ld b, 0
            bit 4, a
            jr nz, .nx
            bit 5, a
            jr z, .l
            ld a, [st_pg]                   ; left: the page before (the first: the picture again)
            and a
            jr z, .x
            dec a
            jr .go
.nx:        ld a, [st_pg]                   ; right / A: the next; A on the last: back
            inc a
            ld c, a
            ld a, [st_np]
            cp c
            ld a, c
            jr nz, .go
            dec b
            jr z, .x
            jr .l
.go:        ld [st_pg], a
            ld a, $98
            ld [S49], a
            call u_fadeout
            jr .re
.x:         ld a, $85
            ld [S49], a
            call u_fadeout
            scf
            ret
; the page st_pg: the window (0,0,20,18), the monster's name and "page / pages" (row 1), the lines from
; row 3 (each: its colour, the codes, 0)
st_scr:     call oam_hide
            call bs_dirty                   ; (the monster's picture went into VRAM over the pool)
            call u_sv2                      ; (BG 0 / 7: the UI's again - bs_pal set the monster's)
            ld hl, U_PALS
            ld de, u_palt
            ld bc, 8
            call memcpy
            ld hl, U_PALS + 7 * 8
            ld de, u_palt + 7 * 8
            ld bc, 8
            call memcpy
            call u_svr
            call u_cls
            ld bc, $0000
            ld de, $1412
            call u_box
            xor a
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [bs_cur]
            ld hl, BS_NAME
            call u_fstr
            ld bc, $0101
            call u_text
            ld a, UP_LABEL                  ; "n/m": the picture is page 1
            ld [u_pal], a
            ld hl, mn_buf
            ld a, [st_pg]
            add a, $82
            ld [hl+], a
            ld a, $C7
            ld [hl+], a
            ld a, [st_np]
            add a, $81
            ld [hl+], a
            ld [hl], 0
            ld bc, $1301
            ld hl, mn_buf
            call u_textr
            ld hl, st_ent + 1               ; past the page count and the pages before
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            inc hl
            ld a, [st_pg]
            ld b, a
.pg:        ld a, b
            and a
            jr z, .p0
            inc hl                          ; (its flags)
.sk:        ld a, [st_ent]                  ; a piece: row ($FF: the page's end), x, attribute, codes, 0
            call rd_byte
            cp $FF
            jr z, .sn
            inc hl
            inc hl
.sc:        ld a, [st_ent]
            call rd_byte
            and a
            jr nz, .sc
            jr .sk
.sn:        dec b
            jr .pg
.p0:        ld a, [st_ent]                  ; the flags: bit 0 the element row
            call rd_byte
            and 1
            call nz, st_els
.seg:       ld a, [st_ent]
            call rd_byte
            cp $FF
            jr z, .done
            ld [st_row], a
            ld a, [st_ent]
            call rd_byte
            ld [st_x], a
            ld a, [st_ent]
            call rd_byte
            ld [st_at], a
            and $7F
            ld [u_pal], a
            ld de, U_FBUF                   ; (u_fstr's buffer: WRAM 2, as u_text reads it)
.cp:        ld a, [st_ent]
            call rd_byte
            ld [de], a
            inc de
            and a
            jr nz, .cp
            push hl
            ld a, [st_row]
            ld c, a
            ld a, [st_x]
            srl a
            srl a
            srl a
            ld b, a
            ld hl, U_FBUF
            ld a, [st_at]
            bit 7, a
            jr nz, .rt
            ld a, [st_x]                    ; (the pen inside the first cell)
            and 7
            call u_text0
            jr .nx
.rt:        call u_textr                    ; (x: its right edge, a cell's)
.nx:        pop hl
            jr .seg
.done:      ld a, 1
            ld [uf_req], a
            ret
; the element row: 7 sprites (OAM 24-30) on row 3, glyph k at x 8 + 21 k + 5, tile 2 k of VRAM bank 1,
; OBJ palette k (strategy.py EL_X0 / EL_DX / EL_ROW)
st_els:     push hl
            xor a                           ; (no member picture sent meanwhile: they share these tiles -
            ld [uj_pend], a                 ;   one left pending from an earlier screen landed over a glyph)
            ld a, STR_BANK0                 ; the glyphs -> VRAM bank 1 tiles $00-$0D (the members'
            ld [vc_src], a                  ;   picture tiles: none on these screens; u_mpal sends
            ld hl, EL_TILES                 ;   them again when a screen needs them)
            ld de, $8000
            ld b, 14
            ld a, 1
            call vcopyx
            ld hl, oam_buf + 4 * 24         ; (OAM 24-30: 0-23 are the members' pictures, which ul.s
            ld c, 0                         ;   outlines - a glyph in 0 got a picture's outline)
.e:         ld a, 3 * 8 + 16
            ld [hl+], a
            ld a, c                         ; x + 8: 21 + 21 k
            add a, a
            add a, a
            ld b, a
            add a, a
            add a, a
            add a, b
            add a, c
            add a, 21
            ld [hl+], a
            ld a, c                         ; (tile 2 k: 8 x 16 sprites, the tile below blank)
            add a, a
            ld [hl+], a
            ld a, c
            or 8
            ld [hl+], a
            inc c
            ld a, c
            cp 7
            jr nz, .e
            pop hl
            ret

; the page: the picture window (0,0,20,14), the values (0,14,20,4)
bs_pscr:    call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $140E
            call u_box
            ld bc, $000E
            ld de, $1404
            call u_box
            ld a, [bs_cur]                  ; its records (CODE12)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, BS_GFX
            add hl, de
            ld de, BS_REC
            ld bc, 32
            ld a, CODE12
            call rd_copy
            ld a, [bs_cur]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, BS_STAT
            add hl, de
            ld de, BS_ST
            ld bc, 8
            ld a, CODE12
            call rd_copy
            call bs_pal
            call bs_tiles
            call bs_cells
            xor a                           ; the values (pool 0-39)
            ld [u_pool], a
            ld a, [bs_cur]
            ld hl, BS_NAME
            call u_fstr
            ld bc, $010F
            call u_text
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $100F
            ld hl, U_LV
            call u_textr
            ld bc, $0110
            ld hl, U_HP
            call u_text
            ld a, 13
            call .w
            ld bc, $0810
            call u_text
            ld bc, $0E10
            ld hl, U_GIL
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [BS_ST]
            ld e, a
            ld d, 0
            call u_ntoa
            ld bc, $130F
            call u_textr
            ld hl, BS_ST + 1
            ld bc, $0710
            call .v
            ld hl, BS_ST + 3
            ld bc, $0D10
            call .v
            ld hl, BS_ST + 5
            ld bc, $1310
            call .v
            ld a, [bs_cur]                  ; "A: Strategy" set into the picture window's frame when it
            ld l, a                         ;   has pages (STR_BANK0's index: bank not 0)
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4000
            add hl, de
            ld a, STR_BANK0
            call rd_byte
            and a
            jr z, .ns
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $120D
            ld hl, U_STRAT
            call u_textr
.ns:        ld a, 1
            ld [uf_req], a
            ret
.v:         push bc
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            call u_ntoa
            pop bc
            jp u_textr
.w:         add a, a                        ; HL = U_STW word A
            ld e, a
            ld d, 0
            ld hl, U_STW
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
; its palettes: BG 0 = black + palette A, BG 7 = black + palette B
bs_pal:     call u_sv2
            ld hl, u_palt
            call .one
            ld hl, BS_REC + 16
            ld de, u_palt + 2
            ld bc, 6
            call memcpy
            ld hl, u_palt + 7 * 8
            call .one
            ld hl, BS_REC + 22
            ld de, u_palt + 7 * 8 + 2
            ld bc, 6
            call memcpy
            jp u_svr
.one:       xor a
            ld [hl+], a
            ld [hl], a
            ret
; its tiles -> VRAM bank 1 $70.. (bosses: 144; summon graphics flipped through WRAM 2)
bs_tiles:   ld a, [BS_REC + 1]
            add a, MGFX_BANK0
            ld [vc_src], a
            ld a, [BS_REC + 2]              ; HL = $4000 + 16 tile
            ld l, a
            ld a, [BS_REC + 3]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $4000
            add hl, de
            ld a, [BS_REC]
            and a
            ld b, 144
            jr nz, .n
            ld a, [BS_REC + 4]
            ld e, a
            ld a, [BS_REC + 5]
            ld d, a
            xor a
.m:         add a, e
            dec d
            jr nz, .m
            ld b, a
.n:         ld a, [BS_REC + 7]
            and a
            jr nz, .flip
            ld de, $8700
            ld a, 1
            jp vcopyx
.flip:      ld de, $8700                    ; 16 tiles at a time: bits reversed in GR_TMP
.fc:        push bc
            push de
            push hl
            ld de, GR_TMP
            ld bc, 256
            ld a, [vc_src]
            call rd_copy
            ld hl, GR_TMP
            ld c, 0
.fb:        ld a, [hl]
            ld b, 8
.fr:        rra
            rl e
            dec b
            jr nz, .fr
            ld [hl], e
            inc hl
            dec c
            jr nz, .fb
            pop hl
            ld de, 256
            add hl, de
            pop de
            push hl
            push de
            ld hl, GR_TMP
            ld b, 16
            ld a, 1
            call vcopy
            pop de
            ld hl, 256
            add hl, de
            ld d, h
            ld e, l
            pop hl
            pop bc
            ld a, b
            sub 16
            ld b, a
            jr nz, .fc
            ret
; its cells: a monster's w x h tiles centred in the window (1-18, 1-12), a boss's 18 x 12 tilemap
; (BDATA3: 2A/8000 + 216 id; tiles below $70 blank); the palette of each 2 x 2 block by its bit
bs_cells:   ld bc, $0101                    ; (the window black: BG 0 colour 0)
.bk:        push bc
            ld a, 0 | 8
            ld [u_at], a
            ld a, U_ZERO
            call u_cellt
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .bk
            ld b, 1
            inc c
            ld a, c
            cp 13
            jr nz, .bk
            ld a, [BS_REC + 4]              ; the corner
            ld b, a
            ld a, 18
            sub b
            srl a
            inc a
            ld [bs_x0], a
            ld a, [BS_REC + 5]
            ld b, a
            ld a, 12
            sub b
            srl a
            inc a
            ld [bs_y0], a
            xor a
            ld [bs_r], a
.r:         xor a
            ld [bs_c], a
.c:         ld a, [bs_r]                    ; the tile: $70 + r w + c, or the boss tilemap's
            ld e, a
            ld a, [BS_REC + 4]
            ld d, a
            call bs_mul
            ld a, [bs_c]
            add a, l
            ld l, a
            jr nc, .c0
            inc h
.c0:        ld a, [BS_REC]
            and a
            jr nz, .boss
            ld a, l
            add a, $70
            jr .t
.boss:      push hl
            ld a, [BS_REC + 6]              ; 216 id
            ld e, a
            ld d, 216
            call bs_mul
            pop de
            add hl, de
            ld de, BD3_BTMAP
            add hl, de
            ld a, BDATA3_BANK
            call rd_byte
            cp $70
            jr nc, .t
            ld a, U_ZERO
.t:         ld [bs_t], a
            ld a, [bs_r]                    ; the block's bit: (r / 2) (w / 2) + c / 2
            srl a
            ld e, a
            ld a, [BS_REC + 4]
            srl a
            ld d, a
            call bs_mul
            ld a, [bs_c]
            srl a
            add a, l
            ld b, a                         ; bit number
            srl a
            srl a
            srl a
            add a, low(BS_REC + 8)
            ld l, a
            ld h, high(BS_REC + 8)
            ld a, b
            and 7
            inc a
            ld c, a
            ld a, [hl]
.sh:        rla
            dec c
            jr nz, .sh
            ld a, 0 | 8                     ; (0: palette A = BG 0; 1: B = BG 7)
            jr nc, .p
            ld a, 7 | 8
.p:         ld [u_at], a
            ld a, [bs_x0]
            ld b, a
            ld a, [bs_c]
            add a, b
            ld b, a
            ld a, [bs_y0]
            ld c, a
            ld a, [bs_r]
            add a, c
            ld c, a
            ld a, [bs_t]
            call u_cellt
            ld hl, bs_c
            inc [hl]
            ld a, [BS_REC + 4]
            cp [hl]
            jp nz, .c
            ld hl, bs_r
            inc [hl]
            ld a, [BS_REC + 5]
            cp [hl]
            jp nz, .r
            ld a, UP_WHITE | 8
            ld [u_at], a
            ret
; E x D -> HL
bs_mul:     ld hl, 0
            ld a, d
            and a
            ret z
            ld d, 0
.l:         add hl, de
            dec a
            jr nz, .l
            ret

; (cart RAM on / off, a string copy: this bank's own, as cfg.s's / sts.s's)
bx_on:      xor a
            ld [$4000], a
            ld a, $0A
            ld [$0000], a
            ret
bx_off:     xor a
            ld [$0000], a
            ret
bx_cp:      ld a, [hl+]
            and a
            ret z
            ld [de], a
            inc de
            jr bx_cp

section wram, $DFB0                         ; (WRAM 2: SVB's bytes; the file screen not open)
xm_cur:     ds 1
xm_song:    ds 1
bs_cur:     ds 1
bs_top:     ds 1
bs_cnt:     ds 1
bs_k:       ds 1
bs_m:       ds 1
bs_x0:      ds 1
bs_y0:      ds 1
bs_r:       ds 1
bs_c:       ds 1
bs_t:       ds 1
st_ent:     ds 3
st_np:      ds 1
st_pg:      ds 1
st_row:     ds 1
st_x:       ds 1
st_at:      ds 1
