; ---- tname.s (bank CODE1): an item's name in dialogue (text.s codes $02 / $18), from NAME_BANK $6000 + 32 id
; (build.py item_names: the name in full, owner 2026-12-03: "no stand-ins"; a name too long for a line breaks
; at a blank, $01, and its byte 31 is 1). Leading blanks and icons dropped (fix:EF0E).
; D = the item, C = the code's length (1: $02, 2: $18) -> B = 0: drawn; B = 1: a two-line name on the page's
; last line: nothing drawn, t_ptr back to the code (the page ends there; the next one starts with the name)
t_name:     ld l, d
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $6000
            add hl, de
            ld a, [t_row]
            cp 4
            jr c, .go
            push hl
            ld a, l
            or 31
            ld l, a
            ld a, NAME_BANK
            call rd_byte
            pop hl
            and a
            jr z, .go
            ld hl, t_ptr
            ld a, [hl]
            sub c
            ld [hl+], a
            jr nc, .b
            dec [hl]
.b:         ld b, 1
            ret
.go:        ld b, 24
            ld a, 1
            ld [t_lead], a
.nc:        ld a, NAME_BANK
            call rd_byte
            and a
            jr z, .x
            dec a
            jr z, .nl
            inc a
            cp $70
            jr c, .ns
            cp $FF
            jr nz, .nf
            ld a, [t_lead]
            and a
            jr nz, .ns
            ld a, $FF
.nf:        push af
            xor a
            ld [t_lead], a
            pop af
            push hl
            push bc
            call t_putc
            pop bc
            pop hl
.ns:        dec b
            jr nz, .nc
.x:         ld b, 0
            ret
.nl:        inc a                           ; ($01: the rest on the next line)
            ld [t_col], a
            ld a, [t_row]
            inc a
            ld [t_row], a
            jr .ns
