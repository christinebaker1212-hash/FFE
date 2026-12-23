; Latin letters for the name and secret-word entry of the file menu (bank 2 of both games).
; One page of 13 x 5 cells; the last cell is a space.  BASE = address of the original code at
; $4600 in Ages; TAIL = free end of the bank.
DEF wPos    EQU $CBB4 + 8       ; $CBBC cursor: row, column
DEF wKindN  EQU $CBB7           ; bit 7: secret word
SECTION "getsym", ROMX[BASE+$115], BANK[2]
getsym:                         ; was: tile under the cursor -> kana code
    ld a, [wPos]
    ld b, a
    and $0F
    ld c, a
    ld a, b
    swap a
    and $0F
    ld b, a
    ld a, c
    inc b
.row
    dec b
    jr z, .got
    add 13
    jr .row
.got
    ld e, a
    ld d, 0
    call symtable
    add hl, de
    ld c, [hl]
    jr putsym
    ds BASE+$17B - @, 0
putsym:
SECTION "grid", ROMX[BASE+$25F], BANK[2]
    ld c, 0                     ; no gaps between the columns
    jr @+10
SECTION "move", ROMX[BASE+$1FE], BANK[2]
    cp 13
SECTION "load", ROMX[BASE+$3E6], BANK[2]
loadsyms:
    ldh a, [$FF70]
    push af
    ld a, 5
    ldh [$FF70], a
    xor a
    ld [$CBBA], a
    ld de, $D000
    call symtable
    ld b, 64
.next
    ld a, [hl+]
    ld c, 0
    call GLYPH
    dec b
    jr nz, .next
    pop af
    ldh [$FF70], a
    ret
    ds BASE+$41B - @, 0
SECTION "tables", ROMX[TAIL], BANK[2]
symtable:
    ld hl, names
    ld a, [wKindN]
    rlca
    ret nc
    ld hl, secrets
    ret
names:   INCBIN "names.bin"
secrets: INCBIN "secrets.bin"
; column of the grid <-> button of the bottom line
cols1:   db $51,0, $50,0, $52,0, $54,1, $53,1, $55,1, $56,1, $57,1, $5A,2, $58,2, $59,2, $5B,2, $5C,2, $FF,$FF
cols2:   db $51,0, $50,0, $52,0, $54,1, $53,1, $55,1, $57,2, $56,2, $58,2, $59,2, $5A,3, $5B,3, $5C,3, $FF,$FF
strcall:
    push de
    ld e, $43
    ld hl, drawstr
    call FARCALL
    pop de
    ld a, b                     ; cells drawn
    or a
    ret z
.adv
    ld hl, 32
    add hl, de
    ld e, l
    ld d, h
    dec b
    jr nz, .adv
    ret
; the fixed strings of the file menu (were 8x16 letters) are pictures now, see strings.bin
SECTION "strings", ROMX[MENUSTR], BANK[2]
    ld b, a
    jp strcall
SECTION "drawstr", ROMX[$4000], BANK[$43]
; b = number of the string; the destination is on the stack.  -> b = cells
drawstr:
    ld hl, sp+6
    ld a, [hl+]
    ld e, a
    ld d, [hl]
    ld l, b
    ld h, 0
    add hl, hl
    ld a, l
    add LOW(strings)
    ld l, a
    ld a, h
    adc HIGH(strings)
    ld h, a
    ld a, [hl+]
    ld h, [hl]
    ld l, a
    ld a, [hl+]
    ld b, a
    push bc
    or a
    jr z, .end
.cell
    push bc
    ld a, [$CBBA]
    ld c, a
    ld b, 16
.row
    ld a, [hl+]
    xor c
    ld [de], a
    inc de
    ld [de], a
    inc de
    dec b
    jr nz, .row
    pop bc
    dec b
    jr nz, .cell
.end
    pop bc
    ret
    ds STRBASE - @, 0
strings: INCBIN "strings.bin"
