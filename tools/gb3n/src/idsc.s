; ---- idsc.s (bank CODE15): an item's description, Select on an item in the Item screen, Equip and the shops
; (owner, 2026-12-03: Select on an item, even in shops, shows text that describes what the item does).
; The pages are made at build time (itemdesc.py: the words of itemdesc_en.py, every claim checked
; against the ROM; the stat rows, bonuses and jobs from the ROM) in the Bestiary's page format (bst.s st_scr):
; ITD_BANK0 $4000 + 3 id = (bank, address; bank 0: none), an entry = page count, then pages of (flags,
; segments of row, x, attribute (bit 7: x is the right edge), codes, 0; $FF).
; id_page: id_item = the item; its pages over the whole screen (the name and "n/m" on row 1); Left / Right / A
; turn pages, A on the last one, B or Select close. Faded out at the end: the caller draws its screen again.
; u_eres = 1 shown (faded out), 0 none (a buzz, nothing changed). (far_call loses A and the flags.)

id_page:    ld a, [id_item]
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4000
            add hl, de
            ld de, id_ent
            ld bc, 3
            ld a, ITD_BANK0
            call rd_copy
            ld a, [id_ent]
            ld [u_eres], a
            and a
            jr nz, .y
            ld a, $86                       ; (none: a buzz)
            ld [S49], a
            ret
.y:         ld a, 1
            ld [u_eres], a
            ld hl, id_ent + 1               ; the page count
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [id_ent]
            call rd_byte
            ld [id_np], a
            ld a, $85
            ld [S49], a
            call u_fadeout
            xor a
            ld [id_pg], a
.re:        call id_scr
            call u_flush
            call u_fadein
.l:         call wait_vbl
            call u_keys
            ld a, [m_new]
            and $06                         ; B or Select: back
            jr nz, .x
            ld a, [m_new]
            ld b, 1
            bit 0, a
            jr nz, .nx
            ld b, 0
            bit 4, a
            jr nz, .nx
            bit 5, a
            jr z, .l
            ld a, [id_pg]                   ; left: the page before
            and a
            jr z, .l
            dec a
            jr .go
.nx:        ld a, [id_pg]                   ; right / A: the next; A on the last: back
            inc a
            ld c, a
            ld a, [id_np]
            cp c
            ld a, c
            jr nz, .go
            dec b
            jr z, .x
            jr .l
.go:        ld [id_pg], a
            ld a, $98
            ld [S49], a
            call u_fadeout
            jr .re
.x:         ld a, $85
            ld [S49], a
            jp u_fadeout

; the page id_pg: the window (0,0,20,18), the item's name with its icon and "n/m" (row 1, the count only for
; more than one page), the segments
id_scr:     call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1412
            call u_box
            xor a
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [id_item]
            call u_iname
            ld bc, $0101
            call u_text
            ld a, [id_np]
            cp 2
            jr c, .one
            ld a, UP_LABEL
            ld [u_pal], a
            ld hl, mn_buf
            ld a, [id_pg]
            add a, $81
            ld [hl+], a
            ld a, $C7
            ld [hl+], a
            ld a, [id_np]
            add a, $80
            ld [hl+], a
            ld [hl], 0
            ld bc, $1301
            ld hl, mn_buf
            call u_textr
.one:       ld hl, id_ent + 1               ; past the page count and the pages before
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            inc hl
            ld a, [id_pg]
            ld b, a
.pg:        ld a, b
            and a
            jr z, .p0
            inc hl                          ; (its flags)
.sk:        ld a, [id_ent]                  ; a segment: row ($FF: the page's end), x, attribute, codes, 0
            call rd_byte
            cp $FF
            jr z, .sn
            inc hl
            inc hl
.sc:        ld a, [id_ent]
            call rd_byte
            and a
            jr nz, .sc
            jr .sk
.sn:        dec b
            jr .pg
.p0:        inc hl                          ; (the flags: none used)
.seg:       ld a, [id_ent]
            call rd_byte
            cp $FF
            jr z, .done
            ld [id_row], a
            ld a, [id_ent]
            call rd_byte
            ld [id_x], a
            ld a, [id_ent]
            call rd_byte
            ld [id_at], a
            and $7F
            ld [u_pal], a
            ld de, U_FBUF                   ; (u_fstr's buffer: WRAM 2, as u_text reads it)
.cp:        ld a, [id_ent]
            call rd_byte
            ld [de], a
            inc de
            and a
            jr nz, .cp
            push hl
            ld a, [id_row]
            ld c, a
            ld a, [id_x]
            srl a
            srl a
            srl a
            ld b, a
            ld hl, U_FBUF
            ld a, [id_at]
            bit 7, a
            jr nz, .rt
            ld a, [id_x]                    ; (the pen inside the first cell)
            and 7
            call u_text0
            jr .nx
.rt:        call u_textr                    ; (x: its right edge, a cell's)
.nx:        pop hl
            jr .seg
.done:      ld a, 1
            ld [uf_req], a
            ret
