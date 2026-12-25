; Secrets and message speed (EX): the command "Secret" of the file screen.
; Works on save RAM only; runs as state $20 of the file screen (mode 2). Pages come from ex_secret.py.

sBtn    = $FFCC
sReq    = $D600          ; the game's list of cells to draw in VBlank
sPage   = $D200
sFile   = $D201
sCur    = $D202          ; cursor of the page
sLen    = $D203          ; symbols entered
sRow    = $D204
sCol    = $D205
sHold   = $D206          ; frames a direction has been held
sGame   = $D207
sType   = $D208
sSum    = $D209
sN      = $D20A
sNew    = $D20B          ; buttons of this frame, with repeats
sKeep   = $D20C          ; 1 = the attributes under our window are not saved yet
sF      = $D210          ; fields to encode: cipher, type, zero, rings, equipment
sSym    = $D220          ; up to 20 symbols, 0-63
fName   = $34F           ; offsets in a save file
fShell  = $30F
fSword  = $34E
fSpeed  = $359           ; $DB59, never used by the game: bits 0-2 message speed (0 = 3), 4 Labrenne, 5 Holodrum
fRupee  = $35D
fInstr  = $365
sAttr   = $D100          ; the attributes of the file screen: window (216), heading (15)
KEY_Y   = 83             ; first line of symbols (ex_secret.py)
CELL0   = $98A1          ; first cell of the window: row 5, column 1

 section bank 0, $2580
; file screen, every frame: states $20 up are ours. bank 1 is mapped
SecretHook:
 ld a, [$DB96]
 cp $20
 jp c, $5E32
 pop hl
 ld a, bank(SecretMain)
 ld [$2100], a
 call SecretMain
 ld a, 1
 ld [$2100], a
 ret
; left / right among Erase, Copy, Secret, and the arrow beside them
SecretArrow:
 ldh a, [sBtn]
 and 3
 jr z, .n
 ld b, a
 call $6CAB
 ld hl, $D000
 ld a, [hl]
 add a, b
 cp 3
 jr c, .s
 sub 3
.s: ld [hl], a
.n: ldh a, [$FFE7]
 and $10
 ret nz
 ld a, [$D000]
 ld b, a
 add a, a
 ld c, a
 add a, a
 add a, a
 add a, b
 add a, a
 add a, a                  ; 36
 add a, c
 add a, $28                ; 38 pixels apart
 ld c, a
 ld hl, $C008
 ld a, $88
 ld [hl+], a
 ld a, c
 ld [hl+], a
 ld a, $BE
 ld [hl+], a
 ld [hl], 0
 ret
SecretHookEnd:

 section bank 72, $4000
SecretMain:
 ld a, [$DB96]
 cp $20
 jr nz, .run
 inc a
 ld [$DB96], a
 xor a
 ld [sFile], a
 ld [sCur], a
 ld [sHold], a
 ld a, 1
 ld [sKeep], a
 jp GoFiles
.run:
 call Buttons
 ld a, [sPage]
 ld hl, States
 add a, a
 ld c, a
 ld b, 0
 add hl, bc
 ld a, [hl+]
 ld h, [hl]
 ld l, a
 jp hl
States: dw StFiles, StMenu, StHow, StEnter, StHear, StNone, StNote, StNote, StNote, StNote, StNote, StNote, StNote

; sNew = newly pressed buttons; a held direction repeats
Buttons:
 ldh a, [sBtn]
 ld c, a
 ldh a, [$FFCB]
 and $0F
 jr nz, .held
 ld [sHold], a
 jr .set
.held:
 ld b, a
 ld hl, sHold
 inc [hl]
 ld a, [hl]
 cp 18
 jr c, .set
 ld [hl], 14
 ld a, c
 or b
 ld c, a
.set:
 ld a, c
 ld [sNew], a
 ret

; ---- show page a: screen off, tiles, attributes, map; Show leaves the screen off for more, Page turns it on
Page:
 call Show
ScreenOn:
 ld a, [$D6FD]
 ldh [$FF40], a
 ret
Show:
 ld [sPage], a
 ld l, a
 ld h, 0
 add hl, hl
 ld d, h
 ld e, l
 add hl, hl
 add hl, hl
 add hl, de                ; 10 bytes each
 ld de, Pages
 add hl, de
 push hl
 call $28CB
 ld a, 1
 ldh [$FF4F], a
 ld hl, sKeep
 bit 0, [hl]
 ld [hl], 0
 call nz, KeepAttr
 ld hl, SymTiles
 ld de, $8C00
 ld b, 64
 call Tiles
 ld hl, SignTiles
 ld de, $8B00
 ld b, 15 * 2
 call Copy8
 ld hl, SignMap            ; heading: 3 rows of 5
 ld de, $9821
 ld b, 3
.sign:
 ld c, 5
.s1:
 xor a
 ldh [$FF4F], a
 ld a, [hl]
 ld [de], a
 ld a, 1
 ldh [$FF4F], a
 ld a, [de]
 or 8
 ld [de], a
 inc hl
 inc e
 dec c
 jr nz, .s1
 ld a, e
 add a, 27
 ld e, a
 dec b
 jr nz, .sign
 pop hl
 ld a, [hl+]
 ld b, a                   ; number of tiles
 inc hl
 ld a, [hl+]
 ld e, a
 ld a, [hl+]
 ld d, a
 push hl
 ld h, d
 ld l, e
 ld de, $9000
 ld a, b
 cp 129
 jr c, .one
 sub 128
 push af
 ld b, 128
 call Tiles
 ld de, $8800
 pop bc
.one:
 call Tiles
 pop hl
 ld a, [hl+]
 ld e, a
 ld a, [hl+]
 ld d, a
 push hl
 call Window               ; attributes, tile bank 1 still on
 xor a
 ldh [$FF4F], a
 pop hl
 ld a, [hl+]
 ld d, [hl]
 ld e, a
 jp Window
; the same places, from the map to sAttr
KeepAttr:
 ld hl, CELL0
 ld de, sAttr
 ld b, 12
.r: ld c, 18
.c: ld a, [hl+]
 ld [de], a
 inc de
 dec c
 jr nz, .c
 ld a, l
 add a, 14
 ld l, a
 jr nc, .n
 inc h
.n: dec b
 jr nz, .r
 ld hl, $9821
 ld b, 3
.h: ld c, 5
.i: ld a, [hl+]
 ld [de], a
 inc de
 dec c
 jr nz, .i
 ld a, l
 add a, 27
 ld l, a
 dec b
 jr nz, .h
 ret
; 18 x 12 bytes from de to the window
Window:
 ld hl, CELL0
 ld b, 12
.r: ld c, 18
.c: ld a, [de]
 inc de
 ld [hl+], a
 dec c
 jr nz, .c
 push de
 ld de, 14
 add hl, de
 pop de
 dec b
 jr nz, .r
 ret
; b tiles from hl, 1 bit per pixel, white on black
Tiles:
 ld c, 8
.l: ld a, [hl+]
 cpl
 ld [de], a
 inc de
 ld [de], a
 inc de
 dec c
 jr nz, .l
 dec b
 jr nz, Tiles
 ret
Copy8:
 ld c, 8
.l: ld a, [hl+]
 ld [de], a
 inc de
 dec c
 jr nz, .l
 dec b
 jr nz, Copy8
 ret

; ---- one tile a to the cell de: at once with the screen off, else through the game's own request list
Put:
 push hl
 push bc
 ld b, a
 ldh a, [$FF40]
 rla
 jr c, .on
 ld a, b
 ld [de], a
 pop bc
 pop hl
 ret
.on:
 ld a, [sReq]
 ld c, a
 add a, 4
 ld [sReq], a
 ld hl, sReq+1
 ld a, l
 add a, c
 ld l, a
 ld a, d
 ld [hl+], a
 ld a, e
 ld [hl+], a
 xor a
 ld [hl+], a
 ld a, b
 ld [hl+], a
 ld [hl], 0
 pop bc
 pop hl
 ret
; ---- the arrow at row a of the list (rows 8, 10, 12), x = $18
ListArrow:
 ld a, [sCur]
 swap a
 add a, $50
 ld b, a
 ld c, $18
 ld d, $BE
; sprite 2 at y b, x c, tile d
Sprite:
 ld hl, $C008
 ld a, b
 ld [hl+], a
 ld a, c
 ld [hl+], a
 ld a, d
 ld [hl+], a
 ld [hl], 0
 ret
SoundMove:
 ld a, $0A
 jr Sound
SoundPick:
 ld a, $13
 jr Sound
SoundBad:
 ld a, $1D
 jr Sound
SoundGood:
 ld a, $02
Sound:
 ldh [$FFF2], a
 ret

; ---- save RAM. hl = address in the chosen file, for the offset de
FileAt:
 call $27CC                ; opens save RAM
 ld a, [sFile]
FileN:
 ld hl, $A105
 ld bc, $3AD
 and a
 jr z, .z
.l: add hl, bc
 dec a
 jr nz, .l
.z: add hl, de
 ret
; does file a exist? nz = yes
Exists:
 ld de, fName
 push af
 call $27CC
 pop af
 call FileN
 ld a, [hl+]
 or [hl]
 inc hl
 or [hl]
 inc hl
 or [hl]
 inc hl
 or [hl]
 ret
; name of file a to the cells de (screen on)
Name:
 push de
 ld de, fName
 call FileN
 pop de
 ld b, 5
.l: push bc
 call $27CC
 ld a, [hl+]
 push hl
 ld l, a
 ld h, 0
 ld bc, NameTile
 add hl, bc
 ld a, [hl]
 pop hl
 call Put
 inc e
 pop bc
 dec b
 jr nz, .l
 ret

; ==== page 0: which file
GoFiles:
 xor a
 call Show
 xor a
.l: push af
 ld l, a
 ld h, 0
 add hl, hl
 ld de, NameAt
 add hl, de
 ld a, [hl+]
 ld e, a
 ld d, [hl]
 pop af
 push af
 call Name
 pop af
 inc a
 cp 3
 jr nz, .l
 ld a, [sFile]
 ld [sCur], a
 jp ScreenOn
NameAt: dw $9908, $9948, $9988
StFiles:
 call MoveList3
 call ListArrow
 ld a, [sNew]
 bit 5, a
 jr nz, Leave
 and $90
 ret z
 ld a, [sCur]
 ld [sFile], a
 call Exists
 jp z, SoundBad
 call SoundPick
 xor a
 ld [sCur], a
 jr GoMenu
; back to the file screen: it loads itself again
Leave:
 call SoundPick
 call $28CB
 ld a, 1
 ldh [$FF4F], a
 ld de, sAttr
 call Window
 ld hl, $9821
 ld b, 3
.h: ld c, 5
.i: ld a, [de]
 inc de
 ld [hl+], a
 dec c
 jr nz, .i
 ld a, l
 add a, 27
 ld l, a
 dec b
 jr nz, .h
 xor a
 ldh [$FF4F], a
 ld hl, CELL0              ; the old tiles with the new attributes would show for a moment
 ld b, 12
.r: ld c, 18
 ld a, $7E
.c: ld [hl+], a
 dec c
 jr nz, .c
 ld de, 14
 add hl, de
 dec b
 jr nz, .r
 call ScreenOn
 xor a
 ld [$DB96], a
 ld [$DBA6], a
 ld [$D000], a
 ret
; sCur 0-2 with up / down
MoveList3:
 ld a, [sNew]
 and $0C
 ret z
 ld b, 1
 bit 3, a
 jr nz, .d
 ld b, 2
.d: ld hl, sCur
 ld a, [hl]
 add a, b
 cp 3
 jr c, .ok
 sub 3
.ok:
 ld [hl], a
 jp SoundMove

; ==== page 1: tell, hear, speed
GoMenu:
 ld a, 1
 call Show
 ld a, [sFile]
 ld de, $98C7
 call Name
 call ShowSpeed
 jp ScreenOn
ShowSpeed:
 call GetSpeed
 add a, $70                ; digit
 ld de, $998F
 jp Put
GetSpeed:
 ld de, fSpeed
 call FileAt
 ld a, [hl]
 and 7
 ret nz
 ld a, 3
 ret
StMenu:
 call MoveList3
 call ListArrow
 ld a, [sNew]
 bit 5, a
 jr z, .nb
 call SoundPick
 jp GoFiles
.nb:
 ld a, [sCur]
 cp 2
 jr z, .speed
 ld b, a
 ld a, [sNew]
 and $90
 ret z
 call SoundPick
 ld a, b
 and a
 jp nz, GoHear
 ld a, 2
 jp Page
.speed:
 ldh a, [sBtn]
 and $93
 ret z
 push af
 call GetSpeed             ; hl = its byte
 pop bc                    ; b = the buttons
 bit 1, b
 jr nz, .slower
 inc a
 cp 6
 jr c, .set
 ld a, 1
 jr .set
.slower:
 dec a
 jr nz, .set
 ld a, 5
.set:
 ld c, a
 ld a, [hl]
 and $F8
 or c
 ld [hl], a
 call SoundMove
 jr ShowSpeed

; ==== page 2: how to enter
StHow:
 ld a, [sNew]
 bit 5, a
 jr nz, BackToMenu
 and $90
 ret z
 call SoundPick
 xor a
 ld [sLen], a
 ld [sRow], a
 ld [sCol], a
 ld a, 3
 jp Page
BackToMenu:
 call SoundPick
 jp GoMenu
; ==== a message: any button goes on
StNote:
 ld a, [sNew]
 and $F0
 ret z
 xor a
 ld [sCur], a
 jr BackToMenu
StHear:
StNone:
 ld a, [sNew]
 and $F0
 ret z
 jr BackToMenu

; ==== page 3: entering
StEnter:
 ld a, [sNew]
 ld b, a
 and $0F
 jr z, .nomove
 ld hl, sCol
 bit 0, b
 jr z, .r1
 inc [hl]
.r1:
 bit 1, b
 jr z, .r2
 dec [hl]
.r2:
 ld a, [hl]
 and 15
 ld [hl], a
 ld hl, sRow
 bit 3, b
 jr z, .r3
 inc [hl]
.r3:
 bit 2, b
 jr z, .r4
 dec [hl]
.r4:
 ld a, [hl]
 and 3
 ld [hl], a
 call SoundMove
.nomove:
 ld a, [sRow]              ; the line under the symbol: 13 pixels a row
 ld b, a
 add a, a
 add a, b
 add a, a
 add a, a
 add a, b
 add a, KEY_Y+19
 ld b, a
 ld a, [sCol]
 add a, a
 add a, a
 add a, a
 add a, $18
 ld c, a
 ld d, $E0
 call Sprite
 ldh a, [sBtn]
 bit 7, a
 jp nz, Finish
 bit 5, a
 jr nz, .erase
 bit 4, a
 ret z
 ld a, [sLen]
 cp 20
 jp nc, SoundBad
 ld c, a
 ld b, 0
 ld hl, sSym
 add hl, bc
 ld a, [sRow]
 swap a
 ld b, a
 ld a, [sCol]
 or b
 ld [hl], a
 push af
 ld a, c
 call Slot
 pop af
 add a, $C0
 call Put
 ld hl, sLen
 inc [hl]
 jp SoundMove
.erase:
 ld a, [sLen]
 and a
 jr z, BackToMenu
 dec a
 ld [sLen], a
 call Slot
 ld a, [LineTile]
 call Put
 jp SoundMove
; de = cell of entered symbol a: two rows of five and five
Slot:
 ld de, $98C4
 cp 10
 jr c, .up
 sub 10
 ld de, $9904
.up:
 cp 5
 jr c, .in
 inc a
.in:
 add a, e
 ld e, a
 ret

Finish:
 ld a, [sLen]
 cp 20
 jr z, .try
 cp 15
 jp nz, SoundBad
.try:
 ld [sN], a
 call Decode
 jr nz, .bad
 ld a, [sLen]
 cp 15
 ld a, [sType]
 jr z, .ring
 and a
 jr nz, .bad
 ; a secret of the other land: once from each
 ld de, fSpeed
 call FileAt
 ld a, [sGame]
 and a
 ld b, $20
 jr z, .hol
 ld b, $10
.hol:
 ld a, [hl]
 and b
 ld a, 7
 jr nz, .good              ; told before
 ld a, [hl]
 or b
 ld [hl], a
 ; a Secret Seashell while they are of use, Rupees after that
 ld de, fSword
 call FileAt
 ld a, [hl]
 cp 2
 jr nc, .rupees
 ld de, fShell
 call FileAt
 ld a, [hl]
 cp $20
 jr nc, .rupees
 add a, 1
 daa
 ld [hl], a
 ld c, 8
 jr .which
.rupees:
 ld de, fRupee
 call FileAt
 ld a, [hl]                ; hundreds
 add a, 2
 cp 10
 jr c, .r
 ld a, $99
 inc hl
 ld [hl-], a
 ld a, 9
.r: ld [hl], a
 ld c, 10
.which:
 ld a, [sGame]
 xor 1
 add a, c
.good:
 push af
 call SoundGood
 pop af
 jp Page
.ring:
 cp 2
 jr nz, .bad
 ld a, 12
 jp Page
.bad:
 call SoundBad
 ld a, 6
 jp Page

; ==== page 4: the secret this file has to tell
GoHear:
 xor a
 ld b, 5
 ld hl, sF
.z: ld [hl+], a
 dec b
 jr nz, .z
 ld de, fInstr
 call FileAt
 ld bc, $0800              ; count the Instruments
.in:
 call $27CC
 ld a, [hl+]
 and 2
 jr z, .no
 inc c
.no:
 dec b
 jr nz, .in
 ld a, c
 ld [sN], a
 ld hl, RingTab
 ld b, 4
.ring:
 ld a, [sN]
 cp [hl]
 inc hl
 jr c, .short
 ld a, [sF+3]
 or [hl]
 ld [sF+3], a
.short:
 inc hl
 dec b
 jr nz, .ring
 ld de, $300               ; equipment carried
 call FileAt
 ld b, 12
.eq:
 call $27CC
 ld a, [hl+]
 ld c, 1
 cp 8                      ; Pegasus Boots
 jr z, .has
 inc c
 cp 7                      ; Magic Rod
 jr nz, .en
.has:
 ld a, [sF+4]
 or c
 ld [sF+4], a
.en:
 dec b
 jr nz, .eq
 ld a, [sF+3]
 ld hl, sF+4
 or [hl]
 ld a, 5
 jp z, Page                ; nothing yet
 ; the name chooses the cipher
 ld de, fName
 call FileAt
 ld b, 5
 xor a
.sum:
 add a, [hl]
 inc hl
 dec b
 jr nz, .sum
 and 7
 ld [sF], a
 ld a, 2
 ld [sF+1], a
 call Encode
 ld a, 4
 call Show
 ld hl, sSym
 ld b, 0
.out:
 ld a, b
 cp 10
 jr c, .up
 add a, $27-10             ; the last five in the middle of row 9
 ld e, a
 ld d, $99
 jr .at
.up:
 call Slot
 ld a, e                   ; row 7
 add a, 32
 ld e, a
.at:
 ld a, [hl+]
 add a, $C0
 call Put
 inc b
 ld a, b
 cp 15
 jr nz, .out
 ; what it carries: labels made of tiles in a row
 ld hl, sF+3
 ld b, [hl]
 inc hl
 ld c, [hl]                ; b rings, c equipment
 ld hl, Labels
.lab:
 ld a, [hl+]
 and a
 jp z, ScreenOn
 bit 7, a
 jr nz, .equip
 and b
 jr .t
.equip:
 and $7F
 and c
.t: ld a, [hl+]
 ld e, a
 ld a, [hl+]
 ld d, a
 ld a, [hl+]               ; first tile, then their number
 push bc
 ld c, a
 ld a, [hl+]
 ld b, a
 jr z, .skip
.p: ld a, c
 call Put
 inc c
 inc e
 dec b
 jr nz, .p
.skip:
 pop bc
 jr .lab
RingTab: db 2, 4, 4, 8, 6, $10, 8, $40      ; Instruments, bit of the ring in its byte ($2A, $2B, $2C, $2E)

; ==== the code of the secrets (03:4836 in both Oracle games): 6 bits a symbol, first the cipher number,
; the last 4 bits are the sum of all symbols
; carry goes in at the end of the sN symbols, the first bit comes out
SShift:
 push hl
 push bc
 push af
 ld a, [sN]
 ld b, a
 ld c, a
 pop af
 push af
 ld hl, sSym-1
 ld a, l
 add a, c
 ld l, a
 pop af
.l: ld a, [hl]
 rla
 ld c, a
 res 6, a
 ld [hl-], a
 ld a, c
 rla
 rla
 dec b
 jr nz, .l
 pop bc
 pop hl
 ret
Encode:
 ld a, 15
 ld [sN], a
 ld hl, sSym
 ld b, a
 xor a
.z: ld [hl+], a
 dec b
 jr nz, .z
 ld hl, Fields
.f: ld a, [hl+]
 cp $FF
 jr z, .sum
 ld e, a
 ld d, 0
 ld a, [hl+]
 ld b, a
 push hl
 ld hl, sF
 add hl, de
 ld c, [hl]
 pop hl
.bit:
 srl c
 call SShift
 dec b
 jr nz, .bit
 jr .f
.sum:
 call Sum
 ld b, a
 ld a, [sSym+14]
 or b
 ld [sSym+14], a
 jr Cipher
Fields: db 0,3, 1,2, 2,8, 2,7, 2,8, 3,8, 2,8, 2,8, 2,8, 2,8, 2,8, 2,8, 4,2, 2,4, $FF
; z = right; sType, sGame
Decode:
 call Cipher
 call SymEnd
 ld a, [hl]
 ld c, a
 and $30
 ld [hl], a
 push bc
 call Sum
 pop bc
 xor c
 and $0F
 ret nz
 xor a
 ld [sType], a
 ld d, 0
.b: and a
 call SShift
 ld a, 0
 rla
 ld e, a
 ld a, d
 cp 3
 jr nz, .n1
 ld a, e
 ld [sType], a
.n1:
 cp 4
 jr nz, .n2
 ld a, [sType]
 sla e
 or e
 ld [sType], a
.n2:
 ld a, d
 cp 21
 jr nz, .n3
 ld a, e
 ld [sGame], a
.n3:
 inc d
 ld a, d
 cp 22
 jr nz, .b
 xor a
 ret
SymEnd:
 ld a, [sN]
 ld hl, sSym-1
 add a, l
 ld l, a
 ret
Sum:
 ld a, [sN]
 ld b, a
 ld hl, sSym
 xor a
.l: add a, [hl]
 inc hl
 dec b
 jr nz, .l
 and $0F
 ret
Cipher:
 ld a, [sSym]
 and $38
 srl a
 ld e, a
 ld d, 0
 ld hl, Keys
 add hl, de
 ld d, h
 ld e, l
 ld hl, sSym
 ld a, [sN]
 ld b, a
 ld a, [de]
 and 7
 jr .x
.l: ld a, [de]
.x: xor [hl]
 ld [hl+], a
 inc de
 dec b
 jr nz, .l
 ret
