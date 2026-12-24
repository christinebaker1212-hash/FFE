; Proportional text for the two Zelda GBC games.
; Assembled over the Japanese ROM (rgblink -O).  Every address of the original code comes from
; tools/zelda/build.py, which finds it by its bytes in each game and passes it as a symbol.

DEF VBANK EQU $41               ; this code, the font and the shift tables
; work RAM bank 7 (the text box's own bank; $D0F0-$D0FF and $D600-$D7FF are not used by the game)
DEF wText    EQU $CBA0          ; +1 kind of box, +6 colour mode
DEF wKind    EQU $CBA1
DEF wMode    EQU $CBA6
DEF wState   EQU $D0C0
DEF wFlags   EQU $D0C1
DEF wOneSfx  EQU $D0C3
DEF wCharSfx EQU $D0C4
DEF wDelay   EQU $D0C5
DEF wAttr    EQU $D0C7
DEF wCell    EQU $D0D0          ; next cell to show
DEF wGlyphSrc EQU $D0D2
DEF wLineTile EQU $D0D3         ; 40 / 60 = tile base of the line
DEF wPen     EQU $D0F0
DEF wMq      EQU $D0F1          ; 0 centred first line, 1 running text
DEF wInst    EQU $D0F2
DEF wChar    EQU $D0F3
DEF wTmp     EQU $D0F4
DEF aChar    EQU $D400          ; per cell: character (0 = end, 20 = blank)
DEF aAttr    EQU $D410
DEF aDelay   EQU $D420
DEF aSfx     EQU $D430
DEF aOne     EQU $D440
DEF aCut     EQU $D450          ; bit 7: a letter runs on into the next cell, bit 6: already completed
DEF bLine    EQU $D200          ; 16 cells x 32 bytes, as uploaded
DEF bFull    EQU $D600          ; the completed cells of cut letters / the running text's 16-pixel window
DEF hBank    EQU $FF97
DEF rBank    EQU $2222
DEF rIF   EQU $FF0F
DEF rLCDC EQU $FF40
DEF rLY   EQU $FF44
DEF rIE   EQU $FFFF
DEF OPTION   EQU $90
DEF DOT      EQU $91

; ---------------------------------------------------------------- bank 0
SECTION "tramp", ROM0[TRAMP]
TextPut::                       ; a = character
    ld c, a
    ld b, 0
TextFar::
    push hl
    ld a, VBANK
    ldh [hBank], a
    ld [rBank], a
    call VwfEntry
    ld a, $3F
    ldh [hBank], a
    ld [rBank], a
    pop hl
    ret
    ds TRAMPEND - @, 0

; ---------------------------------------------------------------- bank 3F: patched places
SECTION "getaddr", ROMX[GETADDR], BANK[$3F]
GetTextAddress:                 ; table in bank 40: group offsets, then lo/hi/bank per text
    push de
    ld a, [wText + 3]
    ld hl, $4000
    rst $18
    call RDTABLE
    ld c, a
    call RDTABLE
    ld b, a
    ld hl, $4000
    add hl, bc
    ld a, [wText + 2]
    ld c, a
    ld b, 0
    add hl, bc
    add hl, bc
    add hl, bc
    call RDTABLE
    ld c, a
    call RDTABLE
    ld b, a
    call RDTABLE
    ld [$D0D4], a
    ld h, b
    ld l, c
    pop de
    ret
    ds GETADDR + $5E - @, 0

SECTION "cellput", ROMX[CELLPUT], BANK[$3F]
    ret                         ; the per-cell values are now written by VwfPut

SECTION "lineinit_call", ROMX[P_LINEINIT], BANK[$3F]
    call LineInit
SECTION "reveal_call", ROMX[P_REVEAL], BANK[$3F]
    call RevealHook
    nop
    nop
    nop
    nop
SECTION "scroll1", ROMX[P_SCROLL1], BANK[$3F]
    jp ScrollUpload
    nop
SECTION "scroll2", ROMX[P_SCROLL2], BANK[$3F]
    jp ScrollUpload
    nop
SECTION "option_call", ROMX[P_OPTION], BANK[$3F]
    ld a, OPTION
SECTION "mq_end", ROMX[P_MQEND], BANK[$3F]
    call MqEmit
    ds 5, 0
SECTION "mq_blank", ROMX[P_MQBLANK], BANK[$3F]
    jp MqBlank
    ld a, $20
    jp MqChar
MqNextJ:
    jp MqNext
SECTION "mq_sym1", ROMX[P_MQSYM1], BANK[$3F]
    jr z, MqNextJ
SECTION "mq_sym2", ROMX[P_MQSYM2], BANK[$3F]
    jr z, MqNextJ
SECTION "mq_measure", ROMX[P_MQMEAS], BANK[$3F]
    call MqMeasure
SECTION "mq_start", ROMX[P_MQSTART], BANK[$3F]
    call MqStart
SECTION "mq_init", ROMX[P_MQINIT], BANK[$3F]
    call MqInit
SECTION "code2", ROMX[P_CODE2], BANK[$3F]
    dw CodeSetPen               ; control code 02 xx: go on to pixel column xx

SECTION "glue", ROMX[GLUE], BANK[$3F]
LineInit:
    xor a
    ld [wPen], a
    ld [wInst], a
    ld hl, aChar
    ld d, h
    ld e, l
    ld b, $60
    jp MEMCLEAR

CodeSetPen:
    pop hl
    call GETCHAR
    push hl
    ld c, a
    ld b, 1
    call TextFar
    pop hl
    pop bc
    ret

; one more cell of the line has been shown: complete the letter that was cut at its left edge.
; out: d=D0 e=D0, a = next cell (stored); hl kept
RevealHook:
    ld de, wCell
    ld a, [de]
    inc a
    ld [de], a
    push af
    push hl
    dec a
    ld c, a
    ld hl, wFlags
    bit 0, [hl]
    jr nz, .instant
    ld a, c
    or a
    jr z, .done
    dec a
    ld c, a
    add LOW(aCut)
    ld l, a
    ld h, HIGH(aCut)
    ld a, [hl]
    and $C0
    cp $80
    jr nz, .done
    set 6, [hl]
    ld a, c
    call .split                 ; e = low byte, a = high offset of cell c
    ld h, a
    ld l, e
    ld a, [wLineTile]
    and $20
    swap a                      ; 40 -> 0, 60 -> 2
    add $94
    add h
    ld d, a
    ld a, h
    add HIGH(bFull)
    ld h, a
    ld bc, $0107
    call QUEUEDMA
    jr .done
.instant:                       ; the rest of the line appears in this very frame
    ld a, [wInst]
    or a
    jr nz, .done
    inc a
    ld [wInst], a
    ld b, 2
    call TextFar
    ld a, [wLineTile]
    and $20
    swap a
    call UPLOADLINE
.done:
    pop hl
    ld de, wCell
    pop af
    ret
.split:
    ld b, a
    and 7
    swap a
    add a
    ld e, a
    ld a, b
    srl a
    srl a
    srl a
    ret

ScrollUpload:
    ld b, 2
    call TextFar
    xor a
    jp UPLOADLINE

MqEmit:
    ld b, 3
    jp TextFar
MqBlank:                        ; blank step between name and description
    call MQSHIFT
    push hl
    call MqEmit
    pop hl
    jp MQSAVE
MqChar:
    call TextPut
MqNext:
    ld a, [wPen]
    cp 8
    jr nc, .emit
    ld a, [wState]
    cp 4
    jp z, MQLOOP4
    jp MQLOOP2
.emit:
    push hl
    call MqEmit
    pop hl
    jp MQSAVE
MqMeasure:                      ; a = character of the first line; z = keep measuring
    push hl
    push bc
    ld c, a
    ld b, 4
    call TextFar
    pop bc
    pop hl
    bit 4, e
    ret
MqStart:                        ; centre the first line
    xor a
    ld [wMq], a
    ld a, [wPen]
    cp 128
    jr c, .ok
    ld a, 128
.ok:
    cpl
    add 129                     ; 128 - width
    srl a
    ld [wPen], a
    jp CELLCLEAR
MqInit:
    xor a
    ld [wPen], a
    call MQPREP
    push af
    push hl
    push bc
    ld b, 5
    call TextFar
    pop bc
    pop hl
    pop af
    ret
GlueEnd:
    ASSERT GlueEnd <= $8000

; ---------------------------------------------------------------- bank 41
SECTION "vwf", ROMX[$4000], BANK[VBANK]
VwfEntry:
    ld a, b
    or a
    jr z, VwfPut
    dec a
    jp z, SetPen
    dec a
    jp z, Merge
    dec a
    jp z, Emit
    dec a
    jp z, Measure
    jp MqReset

; c = character.  returns e = cells used so far (0 for the running text); keeps d
VwfPut:
    push de
    ld a, c
    ld [wChar], a
    ld a, [wGlyphSrc]
    cp 2
    jp z, PutSymbol
    ld a, c
    cp $20
    jr z, .space
    cp OPTION
    jr z, .option
    and $F0
    cp $80
    jr nz, .glyph
    ld a, c                     ; 80+n: n blank pixels
    and $0F
    jr .blank
.space:
    ld a, [Widths + $20]
.blank:
    ld b, a
    call Blank
    jr PutDone
.option:
    ld a, [wPen]
    add 7
    and $F8
    ld [wPen], a
    ld b, 8
    call Blank
    jr PutDone
.glyph:
    ld h, HIGH(Widths)
    ld l, c
    ld b, [hl]                  ; advance
    call Place                  ; -> wPen settled, hl = destination cell, a = 80 if cut
    ld a, b
    ld [wTmp + 2], a
    call GlyphRows              ; bc = rows
    ; colour mode
    ld a, [wChar]
    cp $14
    jr z, .red
    ld a, [wMode]
    and 3
    jr z, .m0
    dec a
    jr z, .red
.m2:
    call DrawM2
    jr .adv
.red:
    call DrawM1
    jr .adv
.m0:
    call DrawM0
.adv:
    ld a, [wTmp + 2]
    ld hl, wPen
    add [hl]
    ld [hl], a
PutDone:
    pop de
    xor a
    ld [wGlyphSrc], a
    ld e, a
    ld a, [wKind]
    cp 2
    ret z
    ld a, [wPen]
    add 7
    rrca
    rrca
    rrca
    and $1F
    ld e, a
    ret

; bc = the 10 rows of the character
GlyphRows:
    ld a, [wChar]
    ld c, a
    swap a
    and $0F
    add HIGH(Font)
    ld b, a
    ld a, c
    swap a
    and $F0
    ld c, a
    ret

; Settle the pen for something b pixels wide (b-1 of them inked) and book its cells.
; Out: hl = address of its first cell's tile data (row 0), wTmp = shift, wTmp+1 = 1 when it
; runs into the next cell, de = tile data of that next cell.  Keeps b.
Place:
    ld a, [wKind]
    cp 2
    jp z, .running
    ld a, [wPen]
    and 7
    jr z, .fits
    ld a, [wPen]                ; a cell has one palette: another one starts a new cell
    rrca
    rrca
    rrca
    and $1F
    add LOW(aChar)
    ld l, a
    ld h, HIGH(aChar)
    ld a, [hl]
    and $DF                     ; 0 or 20
    jr z, .fits
    ld a, l
    add $10
    ld l, a
    ld a, [wAttr]
    cp [hl]
    jr z, .fits
    ld a, [wPen]
    add 7
    and $F8
    ld [wPen], a
.fits:
    ld a, [wPen]
    and 7
    ld [wTmp], a
    ld a, [wPen]
    rrca
    rrca
    rrca
    and $1F
    cp 16
    jr c, .in
    ld a, 15                    ; never past the line (the build checks widths)
.in:
    ld c, a                     ; first cell
    call Book
    ld a, [wTmp]
    add b
    sub 2                       ; last inked pixel
    and $F8
    ld a, 0
    jr z, .one
    ld a, c
    cp 15
    ld a, 0
    jr nc, .one
    inc c
    call Book
    dec c
    ld a, 1
.one:
    ld [wTmp + 1], a
    ld a, c
    call CellAddr               ; hl = bLine + c*32
    ld a, [wTmp + 1]
    or a
    ret z
    ; the letter is cut by the cell edge: keep the cell without it in bLine, complete it in bFull
    push bc
    push hl
    ld a, c
    add LOW(aCut)
    ld e, a
    ld d, HIGH(aCut)
    ld a, $80
    ld [de], a
    ld d, h
    ld e, l
    ld a, h
    add HIGH(bFull) - HIGH(bLine)
    ld h, a
    REPT 32
    ld a, [de]
    ld [hl+], a
    inc e
    ENDR
    pop hl
    ld a, l
    add 32
    ld e, a
    ld a, h
    adc 0
    ld d, a
    ld a, h
    add HIGH(bFull) - HIGH(bLine)
    ld h, a
    pop bc
    ret
.running:
    ld a, [wPen]
    and 7
    ld [wTmp], a
    ld a, [wMq]
    or a
    ld hl, bFull
    jr nz, .r2
    ld a, [wPen]
    rrca
    rrca
    rrca
    and $1F
    cp 15
    jr c, .r1
    ld a, 14
.r1:
    call CellAddr
.r2:
    ld a, [wTmp]
    add b
    sub 2
    and $F8
    jr z, .r3
    ld a, 1
.r3:
    ld [wTmp + 1], a
    ld a, l
    add 32
    ld e, a
    ld a, h
    adc 0
    ld d, a
    ret

; a = cell -> hl
CellAddr:
    ld l, a
    swap a
    add a
    and $E0
    ld h, a
    ld a, l
    ld l, h
    srl a
    srl a
    srl a
    add HIGH(bLine)
    ld h, a
    ret

; cell c shows (part of) wChar.  keeps b, c
Book:
    ld a, c
    add LOW(aChar)
    ld l, a
    ld h, HIGH(aChar)
    ld a, [wChar]
    or a
    jr nz, .nz
    ld a, 1                     ; picture 0
.nz:
    ld [hl], a
    sub DOT
    ld [wTmp + 3], a            ; 0: a dot of an ellipsis
Book2:
    ld a, l
    add $10
    ld l, a
    ld a, [wAttr]
    ld [hl], a
    ld a, l
    add $10
    ld l, a
    ld a, [wDelay]
    ld d, a
    ld a, [wTmp + 3]
    or a
    ld a, d
    jr nz, .norm
    add a                       ; the dots of an ellipsis take their time
.norm:
    ld [hl], a
    ld a, l
    add $10
    ld l, a
    ld a, [wCharSfx]
    ld [hl], a
    ld a, l
    add $10
    ld l, a
    ld a, [wOneSfx]
    or a
    ret z
    ld [hl], a
    xor a
    ld [wOneSfx], a
    ret

; b blank pixels
Blank:
    ld a, [wKind]
    cp 2
    jr z, .adv
    ld a, b
    or a
    ret z
.next:
    ld a, [wPen]
    rrca
    rrca
    rrca
    and $1F
    cp 16
    jr nc, .adv
    ld c, a
    add LOW(aChar)
    ld l, a
    ld h, HIGH(aChar)
    ld a, [hl]
    or a
    jr nz, .booked
    ld [hl], $20
    ld a, 1                     ; normal delay
    ld [wTmp + 3], a
    call Book2
.booked:
    ld a, [wPen]                ; to the next cell edge or the end of the blank
    and 7
    cpl
    add 9                       ; 8 - (pen & 7)
    cp b
    jr nc, .adv
    ld c, a
    ld a, b
    sub c
    ld b, a
    ld a, [wPen]
    add c
    ld [wPen], a
    jr .next
.adv:
    ld a, [wPen]
    add b
    ld [wPen], a
    ret

; control code 02: c = pixel column to go on at
SetPen:
    push de
    xor a
    ld [wChar], a
    ld a, [wPen]
    ld b, a
    ld a, c
    sub b
    jr z, .none
    jr c, .none
    ld b, a
    call Blank
.none:
    jp PutDone

; d page = shift table, bc = rows, hl = destination
MACRO ROWS_M0
    REPT 9
    ld a, [bc]
    inc c
    ld e, a
    ld a, [de]
    ld e, a
    and [hl]
    ld [hl+], a
    ld a, e
    and [hl]
    ld [hl+], a
    ENDR
    ld a, [bc]
    ld e, a
    ld a, [de]
    ld e, a
    and [hl]
    ld [hl+], a
    ld a, e
    and [hl]
    ld [hl], a
ENDM
MACRO ROWS_ONE
    REPT 9
    ld a, [bc]
    inc c
    ld e, a
    ld a, [de]
    and [hl]
    ld [hl+], a
    inc l
    ENDR
    ld a, [bc]
    ld e, a
    ld a, [de]
    and [hl]
    ld [hl], a
ENDM
; \1 = rows macro, \2 = first byte
MACRO DRAW
    push de
    ld a, l
    add \2
    ld l, a
    ld a, [wTmp]
    add HIGH(ShiftR)
    ld d, a
    push bc
    \1
    pop bc
    pop hl
    ld a, [wTmp + 1]
    or a
    ret z
    ld a, l
    add \2
    ld l, a
    ld a, [wTmp]
    add HIGH(ShiftL)
    ld d, a
    \1
    ret
ENDM
DrawM0: DRAW ROWS_M0, 10
DrawM1: DRAW ROWS_ONE, 11       ; high plane only
DrawM2: DRAW ROWS_ONE, 10       ; low plane only

; 2bpp picture: c = (number)*2
PutSymbol:
    ld b, 9                     ; 8 inked pixels
    call Place
    push hl
    push de
    ld a, [wChar]
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    add hl, hl
    ld bc, Symbols
    add hl, bc
    ld b, h
    ld c, l
    pop de
    pop hl
    push de
    push bc
    ld a, [wTmp]
    add HIGH(ShiftR)
    ld d, a
    call .part
    pop bc
    pop hl
    ld a, [wTmp + 1]
    or a
    jr z, .done
    ld a, [wTmp]
    add HIGH(ShiftL)
    ld d, a
    call .part
.done:
    ld hl, wPen
    ld a, [hl]
    add 8
    ld [hl], a
    ld a, [wMode]               ; the colour mode was parked in the high nibble
    swap a
    and $0F
    ld [wMode], a
    jp PutDone
.part:
    ld a, 32
.loop:
    push af
    ld a, [bc]
    inc bc
    ld e, a
    ld a, [de]
    and [hl]
    ld [hl+], a
    pop af
    dec a
    jr nz, .loop
    ret

; copy every completed cell over its cut version
Merge:
    push de
    ld c, 0
.cell:
    ld a, c
    add LOW(aCut)
    ld l, a
    ld h, HIGH(aCut)
    bit 7, [hl]
    jr z, .next
    ld [hl], 0
    ld a, c
    call CellAddr
    ld d, h
    ld e, l
    ld a, h
    add HIGH(bFull) - HIGH(bLine)
    ld h, a
    ld b, 32
.copy:
    ld a, [hl+]
    ld [de], a
    inc e
    dec b
    jr nz, .copy
.next:
    inc c
    ld a, c
    cp 16
    jr c, .cell
    pop de
    ret

; running text: the left 8 pixels of the window become the line's last cell
Emit:
    push de
    ld hl, bFull
    ld de, bLine + 15 * 32
    ld b, 32
.out:
    ld a, [hl+]
    ld [de], a
    inc e
    dec b
    jr nz, .out
    ld de, bFull
    ld b, 32
.shift:
    ld a, [hl]
    ld [de], a
    ld [hl], $FF
    inc l
    inc e
    dec b
    jr nz, .shift
    ld a, [wPen]
    sub 8
    jr nc, .ok
    xor a
.ok:
    ld [wPen], a
    pop de
    ret

Measure:                        ; c = character
    ld a, c
    cp $20
    jr z, .tab
    and $F0
    cp $80
    ld a, c
    jr nz, .tab
    and $0F
    jr .got
.tab:
    ld h, HIGH(Widths)
    ld l, c
    ld a, [hl]
.got:
    ld hl, wPen
    add [hl]
    jr nc, .nc
    ld a, $FF
.nc:
    ld [hl], a
    ld e, 16
    cp 129
    ret nc
    add 7
    rrca
    rrca
    rrca
    and $1F
    ld e, a
    cp 16
    ret c
    dec e                       ; 121-128 pixels still fit
    ret

MqReset:
    push de
    ld a, 1
    ld [wMq], a
    xor a
    ld [wPen], a
    ld hl, bFull
    ld b, 64
    ld a, $FF
.f:
    ld [hl+], a
    dec b
    jr nz, .f
    pop de
    ret

SECTION "shiftR", ROMX[$5000], BANK[VBANK]
ShiftR:
FOR N, 8
    FOR V, 256
    db $FF & ~((~V & $FF) >> N)
    ENDR
ENDR
ShiftL:
FOR N, 8
    FOR V, 256
    db $FF & ~((~V & $FF) << (8 - N))
    ENDR
ENDR
SECTION "font", ROMX[$6000], BANK[VBANK]
Font:   INCBIN "font.bin"
SECTION "widths", ROMX[$7000], BANK[VBANK]
Widths: INCBIN "widths.bin"
SECTION "symbols", ROMX[$7100], BANK[VBANK]
Symbols: INCBIN "symbols.bin"

; ---------------------------------------------------------------- bank 0: switching the LCD off
; The original waits for line $91 and then writes LCDC with the sound and STAT interrupts still on: a long
; interrupt in between lets the frame end first and the LCD goes off while it is drawing. Here the last look at
; LY and the write cannot be separated. Interrupts that were waiting are kept (except VBlank and STAT).
SECTION "lcdoff_jump", ROM0[LCDOFF]
    jp LcdOff
    ds LCDOFF + 41 - @, 0
SECTION "lcdoff", ROM0[$3F40]
LcdOff:
    ldh a, [rLCDC]
    rlca
    ret nc
    push bc
    ldh a, [rIE]
    ld b, a
.again
    ld a, b
    and $FE
    ldh [rIE], a
.wait
    ldh a, [rLY]
    cp $91
    jr c, .wait
    xor a
    ldh [rIE], a
    ldh a, [rLY]
    cp $91
    jr c, .again
    ld a, 3
    ldh [LCDOFFVAR], a
    xor a
    ld [$C497], a
    ld [$C48B], a
    ld [$C485], a
    ldh [rLCDC], a
    ldh a, [rIF]
    and $FC
    ldh [rIF], a
    ld a, b
    ldh [rIE], a
    pop bc
    ret

; ---------------------------------------------------------------- bank 0, Seasons only: animated tiles
; Some rooms (the western coast) have fewer animations than the four slots; for the empty slot the original reads through
; a pointer into the locked save RAM (open bus). The value is never used, the flags in CD30 have the slot off.
IF DEF(ANIMREAD)
SECTION "animread_call", ROM0[ANIMREAD]
    call AnimRead
SECTION "animread", ROM0[$3F80]
AnimRead:                       ; was: ld a, [hl+] / ld [de], a / inc de
    ld a, h
    and $E0
    cp $A0
    ld a, $FF
    jr z, .empty
    ld a, [hl]
.empty
    inc hl
    ld [de], a
    inc de
    ret
ENDC
