; FF2 native engine: the field's dialogue window (bank 1). Our own code, in the mock-up design: a
; full-width window at the bottom of the screen (rows 11-17, on the Game Boy's window layer, so the
; map stays put under it), the text in the menus' proportional letters, pages of five lines laid out
; at build time (dtext.py). The menus' renderer draws it (its screen tiles from $80 on: the field's
; map tiles are $00-$7F). On the Color the window's cells take BG palettes 4 / 5 (the window colour
; and its accent; the map has 0-3); on the plain Game Boy the field's BGP serves both (fdata.py).
;
; Text tables: 0 system messages (FF2's text 2 from $0200), 1 FF2's text 1 (people < $60), 2 text 2
; (people $60-$BF), 3 event text (0D/BF00). Index in the talk bank (TK_TIDX: 3 bytes each).

DLG_ROW    = 11             ; the window's first screen row
DLG_TOP    = 12             ; the first text row

section wram, $C000         ; (shared) the menus' screen buffer rows 0-10 (the dialogue builds rows 11-17)
dl_buf:     ds 256          ; the message being shown
dl_line:    ds 40           ; a line being filled in
section wram, $C2B8         ; (not under the screen buffer: the choice window's cells are drawn there
t_buf:      ds 24           ;   while the answers are needed) the person's script data (FF2's $7B00)
t_resp:     ds 32           ;   answers to keywords $7B20 + k, to key items $7B30 + k
section wram, $D6E2
dl_ptr:     ds 2            ; the next page in dl_buf
dl_on:      ds 1            ; the window is up
dl_kn:      ds 1            ; keywords on the page shown (Learn): id - $F0, x, line
dl_kw:      ds 3 * 6
dl_end:     ds 1            ; the last page was shown
dl_kt:      ds 3            ; dlg_fill: a keyword's line end, line
dl_bank:    ds 1            ; the message's bank (dl_ptr: its next page in ROM; a page is copied into
                            ;   dl_buf when shown, as messages run to 775 bytes)
dl_kany:    ds 1            ; a page of the message had keywords (Learn: FF2's whole-window text)
dl_ltab:    ds 1            ; the message last loaded: table, id
dl_lmsg:    ds 1

section bank 1, $7600
; ---- the message t_res of table t_tab (talk.s), from the field
dlg_req:    ld a, [t_res]
            ld c, a
            ld a, [t_tab]
            ; fall through
; ---- show message C of table A (pages, A / B to go on); the window stays up (dlg_close)
dlg_msg:    call dlg_load
.p:         call dlg_page
            call dlg_wait
            ld a, [dl_end]
            and a
            jr z, .p
            ret
; the message into dl_buf
dlg_load:   ld [dl_ltab], a
            ld h, a                         ; index entry: TK_TIDX + 3 (256 table + id)
            ld a, c
            ld [dl_lmsg], a
            xor a
            ld [dl_kany], a
            ld l, c
            ld d, h
            ld e, l
            add hl, hl
            add hl, de                      ; HL = 3 (256 t + id)
            ld de, TK_TIDX
            add hl, de
            ld a, TALK_BANK
            call far_byte
            ld b, a                         ; bank
            inc hl
            ld a, TALK_BANK
            call far_byte
            ld c, a
            inc hl
            ld a, TALK_BANK
            call far_byte
            ld [dl_ptr + 1], a
            ld a, c
            ld [dl_ptr], a
            ld a, b
            ld [dl_bank], a
            xor a
            ld [dl_end], a
            ret
; the next page from ROM into dl_buf (256 bytes, or up to the bank's end) -> HL = dl_buf
dlg_fetch:  ld a, [dl_ptr]
            ld l, a
            ld a, [dl_ptr + 1]
            ld h, a
            xor a                           ; BC = $8000 - HL, at most 256
            sub l
            ld c, a
            ld a, $80
            sbc a, h
            ld b, a
            and a
            jr z, .n
            ld bc, 256
.n:         ld a, [dl_bank]
            ld de, dl_buf
            call far_copy
            ld hl, dl_buf
            ret

; ---- the next page into the window (built with the menus' renderer, then shown)
dlg_page:   ld hl, smap + 32 * DLG_ROW      ; rows 11-17: the window
            ld c, 7
            call smap_keep
            xor a
            ld [wl_n], a
            ld [dl_n], a
            ld [dl_kn], a
            ld a, low(heap)
            ld [heap_p], a
            ld a, high(heap)
            ld [heap_p + 1], a
            ld b, 0
            ld c, DLG_ROW
            ld d, 20
            ld e, 7
            call win
            call dlg_fetch
            ld c, DLG_TOP
.line:      push bc
            call dlg_fill                   ; one line -> dl_line; A = what ended it
            pop bc
            push af
            push hl
            push bc
            ld hl, dl_line
            ld b, 8
            ld a, S_WHITE
            call tx
            pop bc
            pop hl
            pop af
            inc c
            cp $01
            jr z, .line
            and a
            jr nz, .more
            ld a, 1
            ld [dl_end], a
.more:      ld a, l                         ; (the next page: past what this one used)
            sub low(dl_buf)
            ld e, a
            ld a, h
            sbc a, high(dl_buf)
            ld d, a
            ld a, [dl_ptr]
            ld l, a
            ld a, [dl_ptr + 1]
            ld h, a
            add hl, de
            ld a, l
            ld [dl_ptr], a
            ld a, h
            ld [dl_ptr + 1], a
            ld a, $80                       ; (screen tiles from $80: the map has $00-$7F)
            ld [vw_base], a
            ld a, DLG_ROW                   ; (only the window's rows)
            ld [vw_from], a
            call ty_speed
            ld a, [ty_rate]                 ; typewriter text: the first letter, then the rest
            and a
            jr z, .at
            ld a, 1
.at:        ld [vw_lim], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            call dlg_up
            ld a, SFX_MOVE                  ; (the cursor sound as each page opens: FF1's rule)
            call sfx_play
            ld a, [vw_lim]
            and a
            jr z, .done
            ld a, UIGFX_BANK
            ld hl, vw_typing
            call bank_call
.done:      xor a
            ld [vw_lim], a
            ld [vw_from], a
            ld [vw_base], a
            ret
; the window rows -> the window layer's map ($9C00), attributes (the Color: palette 4, accent 5)
dlg_up:     ld hl, smap + 32 * DLG_ROW
            ld de, $9C00
            ld b, 7
.r:         push bc
            push hl
            push de
            ld bc, 20
            call vram_copy
            pop de
            pop hl
            pop bc
            push hl
            ld hl, 32
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, l
            add a, 32
            ld l, a
            jr nc, .n
            inc h
.n:         dec b
            jr nz, .r
            ldh a, [is_cgb]
            and a
            jr z, .show
            ld hl, sattr + 32 * DLG_ROW
            ld de, $9C00
            ld b, 7
.a:         push bc
            push de
            push hl
            ld de, dl_line                  ; (palette 4, or 5 for the accent)
            ld b, 20
.ac:        ld a, [hl+]
            bit 4, a
            ld a, 4
            jr z, .a4
            inc a
.a4:        ld [de], a
            inc de
            dec b
            jr nz, .ac
            pop hl
            pop de
            push hl
            push de
            ld a, 1
            ldh [rVBK], a
            ld hl, dl_line
            ld bc, 20
            call vram_copy
            xor a
            ldh [rVBK], a
            pop de
            pop hl
            ld bc, 32
            add hl, bc
            push hl
            ld h, d
            ld l, e
            add hl, bc
            ld d, h
            ld e, l
            pop hl
            pop bc
            dec b
            jr nz, .a
.show:      call bn_off                     ; (the banner gives way)
            ld a, [dl_on]
            and a
            ret nz
            ld a, 1
            ld [dl_on], a
            ld a, 8 * DLG_ROW               ; the window layer on (map $9C00)
            ldh [rWY], a
            ld a, 7
            ldh [rWX], a
            ld a, 8 * DLG_ROW + 47 - 8      ; (sprites behind it hidden: fld_sprites)
            ld [f_wtop], a
            ldh a, [rLCDC]
            or $60
            ldh [rLCDC], a
            jp fld_spr_fd                   ; (people behind the window hidden)

; ---- the window off
dlg_close:  xor a
            ld [dl_on], a
            ld a, $FF
            ld [f_wtop], a
            ldh a, [rLCDC]
            and $9F
            ldh [rLCDC], a
            jp fld_spr_fd

; A = the chest item's grammar byte (grammar.py: bits 0-1 the form, bit 2 the name on the next line)
dl_gram:    ld a, [t_item]
            ld l, a
            ld h, 0
            ld bc, NAME_GRAM
            add hl, bc
            ld a, NAMES_BANK
            jp far_byte
; the string at HL (ending in 0) -> DE
dl_put:     ld a, [hl+]
            and a
            ret z
            ld [de], a
            inc de
            jr dl_put
; the chest item's name -> DE (names bank, via str_buf)
dl_iname:   push de
            ld a, [t_item]
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $4000
            add hl, de
            ld a, NAMES_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, NAMES_BANK
            call far_byte
            ld h, a
            ld l, e
            ld de, str_buf
            ld bc, 24
            ld a, NAMES_BANK
            call far_copy
            pop de
            ld hl, str_buf
            jr dl_put
dl_gtab:    dw dl_ga, dl_gan, dl_gwere, dl_gwas  ; (dlg_fill's $06)
dl_ga:      db @"was a ", 0
dl_gan:     db @"was an ", 0
dl_gwere:   db @"were ", 0
dl_gwas:    db @"was ", 0
dl_gex:     db @"!", 0

; one line of the message at HL -> dl_line (members' names filled in, keywords noted); A = the
; byte that ended it ($00 end, $01 next line, $0C next page), HL past it. C = the line's row
dlg_fill:   ld de, dl_line
.c:         ld a, [hl+]
            cp $80
            jr nc, .put
            cp $6E
            jr nc, .put
            cp $01
            jr z, .end
            and a
            jr z, .end
            cp $0C
            jr z, .end
            cp $16
            jr z, .kw
            cp $07
            jr z, .guest
            cp $02
            jr z, .item
            cp $06
            jr z, .gram
            cp $08
            jr z, .gram8
            cp $03
            jr z, .gil
            cp $04
            jr z, .gil
            cp $05
            jr z, .pgil
            cp $10
            jr c, .c
            cp $14
            jr nc, .c
            push hl                         ; $10-$13: member's name ($6102 + 64 m)
            sub $10
            rrca
            rrca
            and $C0
            add a, 2
            ld l, a
            ld h, high(save_page) + 1
            call .name
            pop hl
            jr .c
.gram:      push hl                         ; the chest's item read after "there": was a / was an /
            push bc                         ;   were / was (grammar.py's table, names bank), then its
            call dl_gram                    ;   name and "!" when they fit on this line (owner,
            push af                         ;   2026-12-07)
            and 3
            add a, a
            ld l, a
            ld h, 0
            ld bc, dl_gtab
            add hl, bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call dl_put
            pop af
            bit 2, a
            jr nz, .gx
.gn:        call dl_iname
            ld hl, dl_gex
            call dl_put
.gx:        pop bc
            pop hl
            jp .c
.gram8:     push hl                         ; the name and "!" on a line of their own: only when they did
            push bc                         ;   not fit after the verb
            call dl_gram
            bit 2, a
            jr nz, .gn
            jr .gx
.item:      push hl                         ; the chest's item: its name (names bank)
            push bc
            call dl_iname
            pop bc
            pop hl
            jp .c
.gil:       push hl                         ; the chest's gil: its digits
            push bc
            push de
            ld a, [t_gil]
            ld l, a
            ld a, [t_gil + 1]
            ld h, a
            call gl_clear
            call gl_num
            pop de
            ld hl, gl
            ld a, [gl_n]
            ld b, a
.gc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .gc
            pop bc
            pop hl
            jp .c
.pgil:      push hl                         ; the party's gil (24 bits)
            push bc
            push de
            ld hl, save_page + $1C
            call gl_clear
            call gl_num24
            pop de
            ld hl, gl
            ld a, [gl_n]
            ld b, a
.pc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .pc
            pop bc
            pop hl
            jp .c
.guest:     push hl                         ; the guest's name ($6276)
            ld hl, save_page + $276
            call .name
            pop hl
            jr .c
.kw:        ld a, [dl_kn]                   ; a keyword: id, x, line (x measured here: the line
            cp 6                            ;   as filled, a member's real name before it)
            jr nc, .k3
            ld a, e
            ld [dl_kt], a
            ld a, d
            ld [dl_kt + 1], a
            ld a, c
            ld [dl_kt + 2], a
            push de
            push hl
            ld hl, dl_line                  ; B = the letters' width so far (as dtext: glyph + 1)
            ld b, 0
.kl:        ld a, [dl_kt]
            cp l
            jr nz, .kg
            ld a, [dl_kt + 1]
            cp h
            jr z, .kd
.kg:        ld a, [hl+]
            push hl
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, UG_GLYPH + 8
            add hl, de
            ld a, UIGFX_BANK
            call far_byte
            bit 7, a
            jr z, .k8
            ld a, 8
.k8:        inc a
            add a, b
            ld b, a
            pop hl
            jr .kl
.kd:        ld a, [dl_kn]
            ld e, a
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, dl_kw
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, [hl+]                     ; id
            ld [de], a
            inc de
            inc hl                          ; (dtext's x: not used)
            ld a, b
            ld [de], a
            inc de
            ld a, [dl_kt + 2]
            ld [de], a
            pop de
            ld a, [dl_kt + 2]
            ld c, a
            ld a, [dl_kn]
            inc a
            ld [dl_kn], a
            ld [dl_kany], a
            jr .c
.k3:        inc hl
            inc hl
            jr .c
.put:       ld [de], a
            inc de
            ld a, e
            cp low(dl_line) + 39
            jr c, .c
            dec de
            jr .c
.end:       push af
            xor a
            ld [de], a
            pop af
            ret
.name:      ld b, 6                         ; six letters, the padding ($FF) left out (and any
.nl:        ld a, [hl+]                     ;   byte not a letter: a zero would end the line)
            cp $FF
            jr z, .nn
            cp $6E
            jr c, .nn
            ld [de], a
            inc de
.nn:        dec b
            jr nz, .nl
            ret

; ---- wait for A or B (FF2: any key), with the music running
dlg_wait:   call wait_frame
            ld a, [pad_new]
            and $03
            jr z, dlg_wait
            ret

; ---- the window palettes for the field (the Color): BG 4 = the menus' window palette, BG 5 its
; accent, colour 2 the window colour from Config (cf_apply's colour)
ui_winpal:  ld a, UIGFX_BANK
            ld hl, UG_PALS
            ld de, pal_buf + 32
            ld bc, 8
            call far_copy
            ld a, UIGFX_BANK
            ld hl, UG_PALS + 16
            ld de, pal_buf + 40
            ld bc, 8
            call far_copy
            call cf_rgb                     ; (as cf_apply: RGB555 into BC)
            ld b, a
            ld a, e
            swap a
            rlca
            and $E0
            or d
            ld c, a
            ld a, e
            srl a
            srl a
            srl a
            ld e, a
            ld a, b
            add a, a
            add a, a
            or e
            ld b, a
            ld hl, pal_buf + 32 + 4
            ld [hl], c
            inc hl
            ld [hl], b
            ld hl, pal_buf + 40 + 4
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, UIGFX_BANK                ; the hand's colours -> OBJ 4
            ld hl, UG_PALS + 64
            ld de, pal_buf + 64 + 32
            ld bc, 8
            jp far_copy

; ==== talking with keywords (FF2's 0E/9145): Ask / Learn / Items, the mock-up's way: a small choice
; window over the map (right), the keyword and item lists in the bottom window, Learn's hand on the
; keywords in the text. Answers come from the person's script (t_resp) in FF2's text 1.
section wram, $D4BF
tk_cur:     ds 1            ; the choice (0 Ask, 1 Learn, 2 Items)
section wram, $C300         ; (shared) the list's state: the menus' attribute buffer rows 0-5
tk_k:       ds 1            ; the entry under the hand
tk_n:       ds 1            ; entries
tk_top:     ds 1            ; the first shown
tk_list:    ds 32           ; their ids (keywords $F0-$FF / items) and slots
tk_slots:   ds 32
tk_mode:    ds 1            ; 0 keywords, 1 items
tk_msg:     ds 1            ; the person's message (Learn shows it again)
tk_ov:      ds 1            ; the choice window is over the map
ov_k:       ds 1            ; ov_menu: the entry under the hand, entries
ov_n:       ds 1
ov_w:       ds 2            ;   its words
tk_kw0:     ds 1            ; the greeting's last page had keywords (FF2's $9F)

TK_ROWS    = 5              ; list rows in the bottom window (two columns)
KW_MEM     = $10            ; ext_page: the keyword memory (who, where) x 16

section bank 1, $7600
talk_ui:    ld a, [t_res]
            ld [tk_msg], a
            ld a, [dl_kany]
            ld [tk_kw0], a
            xor a
            ld [tk_cur], a
            ld [tk_ov], a                   ; (no choice window up yet: the byte is shared with the
.ch:        call tk_choice                  ;   menus' attribute rows, which leave anything there)                  ; -> A = 0-2, $FF B
            cp $FF
            jr z, .end
            ld [tk_cur], a
            and a
            jr nz, .nl
            xor a                           ; Ask
            call tk_list_run
            jr .chk
.nl:        dec a
            jr nz, .ni
            call tk_learn
            jr .ch
.ni:        ld a, 1                         ; Items
            call tk_list_run
.chk:       ld a, [t_end]                   ; (an answer that ends the talk, starts an event or a
            ld hl, t_ev                     ;   battle)
            or [hl]
            ld hl, t_btl
            or [hl]
            jr z, .ch
.end:       xor a
            ld [t_end], a
            call ov_hide
            ret

; the choice window (cols 13-19, rows 6-10) with the hand; A -> the choice, $FF for B
tk_choice:  ld hl, tk_words
            ld b, 3
            ld a, [tk_cur]
            call ov_menu
            cp $FF
            ret z
            ld [tk_cur], a
            ret
; a choice window over the map: HL = the words ($01 between), B = how many, A = the first under
; the hand; -> A = the choice, $FF for B. Kept up (ov_hide takes it away)
ov_menu:    ld [ov_k], a
            ld a, b
            ld [ov_n], a
            ld a, [tk_ov]                   ; (already up with these words: kept)
            and a
            jr z, .new
            ld a, [ov_w]
            cp l
            jr nz, .new
            ld a, [ov_w + 1]
            cp h
            jr z, .up
.new:       ld a, l
            ld [ov_w], a
            ld a, h
            ld [ov_w + 1], a
            push hl
            call ov_begin
            ld b, 13
            ld c, 6
            ld d, 7
            ld e, 5
            call win
            pop hl
            ld b, 13 * 8 + 14
            ld c, 7
            ld a, S_WHITE
            call tx
            call ov_show
            call fld_spr_fd                 ; (people behind the window hidden)
.up:        call .hand
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [ov_n]
            ld c, a
            ld a, [ov_k]
            bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, c
            dec a
.nu:        bit 7, b
            jr z, .nd
            inc a
            cp c
            jr c, .nd
            xor a
.nd:        ld hl, ov_k
            cp [hl]
            jr z, .l
            ld [hl], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            call .hand
            jr .l
.a:         ld a, SFX_OK
            ld [sfx_req], a
            call dhand_off
            ld a, [ov_k]
            ret
.b:         ld a, SFX_OK
            ld [sfx_req], a
            call dhand_off
            ld a, $FF
            ret
.hand:      ld a, [ov_k]                    ; at x 13 * 8 + 2, row 7 + k
            add a, 7
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 13 * 8 - 3
            jp dhand


; ---- the keyword (A = 0) or item (A = 1) list in the bottom window; A on an entry: the person's
; answer, or FF2's "?" ($43) / "You can't use this." ($44)
tk_list_run: ld [tk_mode], a
            ld hl, save_page + $80          ; keywords $6080-$608F, items $6060-$607F: the filled
            ld b, 16                        ;   slots
            and a
            jr z, .k
            ld hl, save_page + $60
            ld b, 32
.k:         ld c, 0
            ld de, tk_list
            xor a
            ld [tk_n], a
.f:         ld a, [hl+]
            and a
            jr z, .fn
            ld [de], a
            push de
            ld a, e
            add a, 32
            ld e, a
            ld a, c
            ld [de], a                      ; (its slot)
            pop de
            inc de
            ld a, [tk_n]
            inc a
            ld [tk_n], a
.fn:        inc c
            dec b
            jr nz, .f
            xor a
            ld [tk_k], a
            ld [tk_top], a
            ld a, [tk_n]
            and a
            jr nz, .draw
            ret                             ; (nothing to show)
.draw:      call tk_ldraw
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            call tk_cols                    ; (C = entries a row: 2 keywords, 1 item)
            ld a, [tk_k]
            bit 6, b                        ; up / down: a row, left / right: a column (keywords)
            jr z, .nu
            sub c
.nu:        bit 7, b
            jr z, .nd
            add a, c
.nd:        dec c
            jr z, .nr
            bit 5, b
            jr z, .nlf
            dec a
.nlf:       bit 4, b
            jr z, .nr
            inc a
.nr:        bit 7, a
            jr nz, .l
            ld hl, tk_n
            cp [hl]
            jr nc, .l
            ld hl, tk_k
            cp [hl]
            jr z, .l
            ld [hl], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            ld a, [tk_mode]                 ; (the page: 2 TK_ROWS keywords, TK_ROWS items)
            and a
            jr nz, .pi
            ld a, [tk_top]
            ld b, a
            ld a, [tk_k]
            sub b
            jr c, .pg
            cp 2 * TK_ROWS
            jr c, .hd
.pg:        ld a, [tk_k]
            and $FE
            cp 2 * TK_ROWS
            jr c, .p0
            sub 2 * TK_ROWS - 2
.p0:        ld [tk_top], a
            jr .draw
.pi:        ld a, [tk_top]                  ; (items: one a row, the list scrolled a row)
            ld b, a
            ld a, [tk_k]
            sub b
            jr c, .pu
            cp TK_ROWS
            jr c, .hd
            ld a, [tk_k]
            sub TK_ROWS - 1
            jr .p0
.pu:        ld a, [tk_k]
            jr .p0
.hd:        call tk_lhand
            jr .l
.b:         ld a, SFX_OK
            ld [sfx_req], a
            call dhand_off
            ld a, [tk_msg]                  ; (back to the person's words)
            ld [t_res], a
            jp dlg_req
.a:         ld a, SFX_OK
            ld [sfx_req], a
            call dhand_off
            ld a, [tk_k]
            ld e, a
            ld d, 0
            ld hl, tk_list
            add hl, de
            ld a, [hl]
            ld c, a
            ld a, [tk_mode]
            and a
            jr nz, .it
            ld a, c                         ; a keyword: t_resp + (id - $F0)
            sub $F0
            ld [t_kw], a
            ld e, a
            ld hl, t_resp
            add hl, de
            ld a, [hl]
            and a
            ld b, $43
            jr z, .sys
            jr .say
.it:        ld a, c                         ; an item: key items (< $10) only, t_resp + $10 + id
            cp $10
            ld b, $44
            jr nc, .sys
            or $80
            ld [t_kw], a
            and $7F
            add a, $10
            ld e, a
            ld hl, t_resp
            add hl, de
            ld a, [hl]
            and a
            jr z, .sys
.say:       ld c, a                         ; the answer (the person's text table), then what
            ld a, [t_tab]                   ;   follows it (talk.py KW / IT)
            call dlg_msg
            ld a, TALK_BANK
            ld hl, talk_post
            jp bank_call
.sys:       ld c, b
            xor a
            jp dlg_msg

; the list page: two columns from tk_top, condensed letters
tk_ldraw:   call dlg_begin
            ld a, [tk_top]
            ld c, a
            ld b, 0
.e:         ld a, [tk_n]
            cp c
            jr z, .done
            push bc
            call tk_cols
            ld a, c
            pop bc
            push bc
            ld c, a
            ld a, b
            dec c                           ; (items: one column of TK_ROWS)
            jr z, .one
            cp 2 * TK_ROWS
            jr .chk
.one:       cp TK_ROWS
.chk:       pop bc
            jr z, .done
            push bc
            ld e, c
            ld d, 0
            ld hl, tk_list
            add hl, de
            ld a, [hl]
            push af
            call tk_bpos                    ; column (x 12 / 84), row DLG_TOP + its row
            ld d, a
            ld a, c
            ld c, a
            ld b, d
            pop af
            ld d, S_WHITE | S_COND
            call tx_name
            pop bc
            inc b
            inc c
            jr .e
.done:      call dlg_render
            ; fall through
tk_lhand:   ld a, [tk_top]
            ld b, a
            ld a, [tk_k]
            sub b
            ld b, a
            call tk_bpos
            sub 17
            ld d, a
            ld a, c
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, d
            jp dhand

; C = the list's entries a row: 2 keywords (two columns), 1 item (item names up to 90 pixels wide)
tk_cols:    ld a, [tk_mode]
            and a
            ld c, 2
            ret z
            dec c
            ret
; B = the entry on the page -> A = its x (12 / 84), C = its text row (DLG_TOP + row); B kept
tk_bpos:    call tk_cols
            dec c
            ld a, b
            jr z, .one
            srl a
.one:       add a, DLG_TOP
            ld c, a
            ld a, [tk_mode]
            and a
            ld a, 12
            ret nz
            bit 0, b
            ret z
            ld a, 84
            ret

; ---- Learn: the person's words again on the page with keywords, the hand on each; A learns it
tk_learn:   ld a, [tk_kw0]                  ; (FF2's 0E/933B: nothing when the greeting had no
            and a                           ;   keywords; the keywords on the page shown, else
            jr z, .none                     ;   the greeting again)
            ld a, [dl_kn]
            and a
            jr nz, .got
            ld a, [dl_kany]                 ; (keywords on another page of the last message: it
            and a                           ;   again, as FF2 kept its whole text in the window)
            jr z, .grt
            ld a, [dl_lmsg]
            ld c, a
            ld a, [dl_ltab]
            jr .ld
.grt:       ld a, [tk_msg]
            ld c, a
            ld a, [t_tab]
.ld:        call dlg_load
.pg:        call dlg_page                   ; (the first page with keywords)
            ld a, [dl_kn]
            and a
            jr nz, .got
            ld a, [dl_end]
            and a
            jr z, .pg
.none:      ld c, $3F                       ; "You have no words you can learn."
            xor a
            jp dlg_msg
.got:       xor a
            ld [tk_k], a
.h:         call .hand
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            and $F0
            jr z, .l
            ld a, [tk_k]
            inc a
            ld hl, dl_kn
            cp [hl]
            jr c, .s
            xor a
.s:         ld [tk_k], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            jr .h
.b:         ld a, SFX_OK
            ld [sfx_req], a
            jp dhand_off
.a:         ld a, [tk_k]                    ; FF2's learn (0E/9597): to the front of the list
            ld e, a
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, dl_kw
            add hl, de
            ld a, [hl]
            add a, $F0
            call kw_learn
            ld a, SFX_OK
            ld [sfx_req], a
            jr .l
.hand:      ld a, [tk_k]                    ; at the keyword: x - 17 + 8, its row
            ld e, a
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, dl_kw + 1
            add hl, de
            ld a, [hl+]
            add a, 8 - 14
            ld b, a
            ld a, [hl]
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            jp dhand

; A = keyword: learned (FF2's 0E/9597): already known -> moved to the front; new -> the list moves
; down one, it goes first, song 9. The keyword memory: who and where (ext_page KW_MEM + 2 (id - $F0))
kw_learn:   ld c, a
            ld hl, save_page + $80
            ld b, 16
.f:         ld a, [hl]
            cp c
            jr z, .known
            inc hl
            dec b
            jr nz, .f
            ld hl, save_page + $8F          ; new: the list down one
            ld b, 15
.d:         dec hl
            ld a, [hl+]
            ld [hl-], a
            dec b
            jr nz, .d
            ld a, c
            ld [save_page + $80], a
            ld a, $49
            ld [MZ + $E0], a
            jr .mem
.known:     ld a, l                         ; known: the ones before it down one, it first
            sub low(save_page + $80)
            jr z, .mem
            ld b, a
.k:         dec hl
            ld a, [hl+]
            ld [hl-], a
            dec b
            jr nz, .k
            ld a, c
            ld [save_page + $80], a
.mem:       ld a, c                         ; (the keyword memory)
            sub $F0
            add a, a
            ld e, a
            ld d, 0
            ld hl, ext_page + KW_MEM
            add hl, de
            ld a, [t_npc]
            ld [hl+], a
            ld a, [f_map]
            ld [hl], a
            ret

; ---- the bottom window built again (empty), then its texts drawn (dlg_render)
dlg_begin:  ld hl, smap + 32 * DLG_ROW
            ld c, 7
            call smap_keep
            xor a
            ld [wl_n], a
            ld [dl_n], a
            ld [dl_kn], a
            ld a, low(heap)
            ld [heap_p], a
            ld a, high(heap)
            ld [heap_p + 1], a
            ld b, 0
            ld c, DLG_ROW
            ld d, 20
            ld e, 7
            jp win
dlg_render: ld a, $80
            ld [vw_base], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            xor a
            ld [vw_base], a
            jp dlg_up

; ---- the hand (field): sprite tiles $7C-$7F (fld_gfx), OAM 36-39; B = x, C = y
dhand:      ld hl, oam_buf + 4 * 36
            ld d, $7C
            ld e, 0
.e:         ld a, c
            bit 1, e
            jr z, .y
            add a, 8
.y:         add a, 16 + HAND_DY
            ld [hl+], a
            ld a, b
            bit 0, e
            jr z, .x
            add a, 8
.x:         add a, 8
            ld [hl+], a
            ld a, d
            ld [hl+], a
            inc d
            ld a, 4                         ; (OBJ palette 4 on the Color: the hand's)
            ld [hl+], a
            inc e
            ld a, e
            cp 4
            jr nz, .e
            ret
dhand_off:  ld hl, oam_buf + 4 * 36
            ld b, 16
            xor a
.l:         ld [hl+], a
            dec b
            jr nz, .l
            ret

; ---- a window over the map (the choice): built in smap rows 6-10 with the map's free tiles (ids
; from the tile set's count up to $7F), copied into the BG map where the screen shows it
ov_begin:   xor a
            ld [wl_n], a
            ld [dl_n], a
            ld a, low(heap)
            ld [heap_p], a
            ld a, high(heap)
            ld [heap_p + 1], a
            ret
ov_show:    ld a, [f_ntile]                 ; (the tile set's free ids when 16 are left; else the
            cp $71                          ;   dialogue's top 16, $D0-$DF, the dialogue kept below
            ld b, $80                       ;   them while the window is up (vw_dcap). Town tile set
            jr c, .lo                       ;   5 has 127 tiles: the window had one, the hand and a
            ld a, $D0                       ;   scrap of a letter; owner, 2026-12-03)
            ld [vw_dcap], a
            ld b, T_PRIV
.lo:        ld [vw_base], a
            ld a, b
            ld [vw_cap], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            xor a
            ld [vw_base], a
            ld [vw_cap], a
            ld a, 1
            ld [tk_ov], a
            ld [f_ovr], a
            ld c, 6                         ; rows 6-10, columns 13-19 -> the BG map
.r:         ld b, 13
.c:         push bc
            call cell
            ld a, [hl]
            push af                         ; (the tile)
            ld de, SATTR_OFS
            add hl, de
            ld a, [hl]
            bit 4, a
            ld a, 4
            jr z, .p
            inc a
.p:         ld d, a                         ; D = attribute (palette 4 / 5), E = tile
            pop af
            ld e, a
            call ov_bg                      ; HL = the BG cell
            di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld [hl], e
            ei
            ldh a, [is_cgb]
            and a
            jr z, .nc
            ld a, 1
            di
            ldh [rVBK], a
.w2:        ldh a, [rSTAT]
            bit 1, a
            jr nz, .w2
            ld [hl], d
            xor a
            ldh [rVBK], a
            ei
.nc:        pop bc
            inc b
            ld a, b
            cp 20
            jr nz, .c
            inc c
            ld a, c
            cp 11
            jr nz, .r
            ret
; screen cell (B, C) -> HL = its BG map cell (the map at rest: SCX / SCY on whole tiles)
ov_bg:      push de
            ld a, [scy_v]
            srl a
            srl a
            srl a
            add a, c
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [scx_v]
            srl a
            srl a
            srl a
            add a, b
            and 31
            add a, l
            ld l, a
            ld a, h
            add a, $98
            ld h, a
            pop de
            ret
; the map under the choice window drawn again
ov_hide:    ld a, [tk_ov]
            and a
            ret z
            xor a
            ld [vw_dcap], a
            ld [tk_ov], a
            ld [f_ovr], a
            call fld_redraw
            jp fld_spr_fd                   ; (people behind it shown again)

; -> ty_rate = Config's Text Speed in letters a second (0: at once); stored 0 Normal, 1 Fast, 2 Faster,
; 3 Instant, 4 Slow (zero: the default)
ty_speed:   ld a, [CF_TSPD]
            cp 5
            jr c, .k
            xor a
.k:         ld e, a
            ld d, 0
            ld hl, .t
            add hl, de
            ld a, [hl]
            ld [ty_rate], a                 ; (moved from vwf.s: its bank was full)
            ret
.t:         db 21, 32, 60, 0, 12
