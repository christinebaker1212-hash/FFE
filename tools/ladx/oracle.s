; Link's Awakening items in the two Oracle games: Pegasus Boots and Magic Rod, handed over by a ring secret of
; Dreaming Island EX. One source for both games; the addresses of each game's own routines come from oracle.py.
; Lines between ;#AGES / ;#SEASONS and ;#END belong to one game.

 section bank 1, FREE1
HeaderTab:                      ; the table of object pictures, one entry longer
 INCTAB
 dw RodHeader
RodHeader: db bank(RodSwing), high(RodSwing), low(RodSwing), $85, $21, $09

 section bank 3, FREE3
; a ring secret has been accepted: the rings as always, then the two spare bits if it comes from the island
LoadRings:
 call $498D
 ld hl, $CECC
 ld a, [hl]
 and 3
 ld b, a
 ld a, [$CEC2]              ; the number of the file: only the island's secrets have 0
 ld c, a
 ld a, [$CEC3]
 or c
 ld [hl], 0
 ret nz
 ld a, [TREASURE + (BOOTS >> 3)]
 bit BOOTS & 7, a
 jr z, .noboots
 res 0, b
.noboots:
 ld a, [TREASURE + (ROD >> 3)]
 bit ROD & 7, a
 jr z, .norod
 res 1, b
.norod:
 ld a, b
 or $80
 ld [hl], a                 ; read by the snake's script
 ret

 section bank 6, FREE6
; Pegasus Boots: what the fruit does, without using one up
BootsParent:
;#AGES
 ld a, [$D101]
 cp $13
 jp z, CLEAR
 call WATER
 jp nz, CLEAR
;#END
 ld a, [AIR]
 or a
 jp nz, CLEAR
 ld a, [TREASURE + 4]
 bit 2, a                   ; the file knows Zip-Zip Fruit
 jr z, Cannot
 ld hl, SPEEDUP
 ld a, [hl+]
 or [hl]
 jp nz, CLEAR
 ld a, $03
 ld [hl-], a
 ld [hl], $C0
 ld hl, $DF00
 ld a, $03
 ld [hl+], a
 ld [hl], $1A
 jp CLEAR
Cannot:
 ld a, $5A
 call SOUND
 jp CLEAR

; Magic Rod: Link swings it, the item itself (RodItem) lets the fire go
RodParent:
 ld e, $04
 ld a, [de]
 or a
 jr nz, .swing
 ld a, [SHOTS]
 or a
 jp nz, CLEAR
;#AGES
 call WATER
 jp nz, CLEAR
;#END
 ld a, [TREASURE + 4]
 bit 0, a                   ; Hot-Hot Fruit
 jr z, Cannot
 ld a, [TREASURE + (SHOOTER >> 3)]
 bit SHOOTER & 7, a
 jr z, Cannot
 call LINKDIR
 call ANIMLOAD
 jp CHILD
.swing:
 ld e, $21
 ld a, [de]
 rlca
 jp nc, ANIMATE
 jp CLEAR

 section bank 7, FREE7
RodItem:
 call KNOCK
 ld e, $04
 ld a, [de]
 or a
 jr z, .start
 dec a
 jr z, .swing
 dec a
 ret nz
; the fire is out: it stops at the first wall
 ld e, $31
 ld a, [de]
 ld h, a
 ld l, $01
 ld a, [hl]
 cp $20
 jr nz, .done
 ld l, $04
 ld a, [hl]
 or a
 ret z
;#AGES
 ld l, $34
 ld [hl], $01
;#END
.done:
 ld e, $04
 ld a, $03
 ld [de], a
 ret
.start:
 ld h, d
 ld l, $06
 ld [hl], FIRE
;#SEASONS
 ld a, $01
 ld e, $04
 ld [de], a
 ld l, $00
 ld [hl], $03
;#END
 ld a, $74
 call SOUND
 ld a, HEADER
 call WEAPON
 call ITEMGFX
;#AGES
 xor a
 call SETANIM
;#END
 jp VISIBLE
.swing:
 ld h, d
 ld l, $06
 dec [hl]
 ret nz
 ld l, $04
 inc [hl]
 call FREEITEM
 ret nz
 ld a, h
 ld e, $31
 ld [de], a
 inc [hl]
 inc l
 ld [hl], $20               ; the fire of Hot-Hot Fruit
 inc l
 ld [hl], $01               ; as a shot
 push de
 ld de, $D008
 ld l, $08
 ld b, $08
 call COPY
 pop de
 ld a, [$D008]
 rlca
 rlca
 rlca
 ld l, $09
 ld [hl], a
 ld a, $72
 jp SOUND

 section bank SCRIPT, FREES
; the snake after a secret (its own words when it was no secret of the island)
Snake:
 db $CB, $CC, $CE, $00
 dw OLDSNAKE
 db $98, T_RINGS
 db $CB, $CC, $CE, $80
 dw .end
 db $F6, $98, T_GIFT, $F6
 db $CB, $CC, $CE, $82
 dw .rod
 db $DE, BOOTS, $00, $F6
 db $CB, $CC, $CE, $81
 dw .end
.rod:
 db $DE, ROD, $00, $F6
.end:
 db $00

 section bank $60, $4000
RodSwing:
 INCSWING
