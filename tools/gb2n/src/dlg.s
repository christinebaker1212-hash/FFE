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
t_buf:      ds 24           ; the person's script data (FF2's $7B00)
t_resp:     ds 32           ;   answers to keywords $7B20 + k, to key items $7B30 + k
dl_line:    ds 40           ; a line being filled in
section wram, $D6E2
dl_ptr:     ds 2            ; the next page in dl_buf
dl_on:      ds 1            ; the window is up
dl_kn:      ds 1            ; keywords on the page shown (Learn): id - $F0, x, line
dl_kw:      ds 3 * 6
dl_end:     ds 1            ; the last page was shown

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
dlg_load:   ld h, a                         ; index entry: TK_TIDX + 3 (256 table + id)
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
            ld h, a
            ld l, c
            ld a, b
            ld de, dl_buf
            ld bc, 256
            call far_copy
            ld hl, dl_buf
            ld a, l
            ld [dl_ptr], a
            ld a, h
            ld [dl_ptr + 1], a
            xor a
            ld [dl_end], a
            ret

; ---- the next page into the window (built with the menus' renderer, then shown)
dlg_page:   ld hl, smap + 32 * DLG_ROW      ; rows 11-17: the window
            ld bc, 32 * 7
            ld a, T_OUTS
            call memset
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
            ld a, [dl_ptr]
            ld l, a
            ld a, [dl_ptr + 1]
            ld h, a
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
.more:      ld a, l
            ld [dl_ptr], a
            ld a, h
            ld [dl_ptr + 1], a
            ld a, $80                       ; (screen tiles from $80: the map has $00-$7F)
            ld [vw_base], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            xor a
            ld [vw_base], a
            ; fall through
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
.show:      ld a, [dl_on]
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
.guest:     push hl                         ; the guest's name ($6276)
            ld hl, save_page + $276
            call .name
            pop hl
            jr .c
.kw:        ld a, [dl_kn]                   ; a keyword: id, x, line
            cp 6
            jr nc, .k3
            push de
            push hl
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
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            pop de
            ld a, [dl_kn]
            inc a
            ld [dl_kn], a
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
.name:      ld b, 6                         ; six letters, the padding ($FF) left out
.nl:        ld a, [hl+]
            cp $FF
            jr z, .nn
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
            ret
