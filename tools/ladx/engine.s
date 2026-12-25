; English dialogue engine (bank $40) and its hooks in bank 0.
; Keeps the Japanese engine's state machine ($C19F), character counter ($C170/$C164), choice ($C177)
; and timing: a page takes as many frames to type as the Japanese page it replaces.
;
; GBC: a 128x40 bitmap in WRAM bank 6, shown through 80 tiles in VRAM bank 1 ($9000-$94FF; the game
; never uses tiles of that bank). GB / SGB: the game's own 32 tiles ($8D00-$8EFF), two rows at a time.
;
; Lines between `;#DX` or `;#EX` and `;#END` are for one version only (build.py). EX = colour only, letters of 10 rows.

wState  = $C19F
wIdxLo  = $C170
wIdxHi  = $C164
wDelay  = $C172
wAnim   = $C16F
wChoice = $C177
wDlgLo  = $C173
wDlgHi  = $C112
wPaused = $C1CC
wBoxHi  = $C12E
wBoxLo  = $C12F
wVoice  = $C5AB
hCGB    = $FFFE
hFill   = $FFE8
hBtn    = $FFCC
wReq    = $D600
; 20 bytes after the saved background ($D500-$D56B); nothing in the game refers to them
vPtr    = $D56C
vBank   = $D56E
vPen    = $D56F
vLine   = $D570
vName   = $D571
vAcc    = $D572
vG      = $D573
vF      = $D574
vFrame  = $D575
vEnd    = $D576
vLines  = $D577
vCol    = $D578
vCnt    = $D579
vRow    = $D57A
vRows   = $D57B
vScroll = $D57C
vCells  = $D57D
vY      = $D57E
vFlags  = $D57F          ; bit0 resume line (GB), bit1 a glyph was typed since the last voice beat
; engine-only bytes of the Japanese code, free again
vGRow   = $C171          ; GB: view row being typed (0 upper, 1 lower)
vGSet   = $C108          ; GB: tile set of that row (0 $D0-$DF, 1 $E0-$EF)
vGTyped = $C3C3          ; GB: rows typed since the last wait
vRush   = $C171          ; EX: 1 = A or B was pressed while the page was typed, the rest comes at once
vTick   = $C108          ; EX: eighths of a step left over
vSpeed  = $DB59          ; EX: bits 0-2 message speed 1-5 (0 = 3), saved with the file (ex_secret.s)
vSteps  = $C3C3          ; GBC: 8 px steps of the page turn
gRing   = $DC40          ; GB: two tiles being composed (GBC palette buffer, unused on GB)
gOut    = $DC60          ; GB: the same, ready for VBlank

 section bank 0, $2318
Dialog0:
 ld a, [wState]
 and a
 ret z
 ld a, bank(DlgMain)
 ld [$2100], a
 jp DlgMain
; read one text byte: hl = address, vBank = bank
ReadByte:
 ld a, [vBank]
 ld [$2100], a
 ld a, [hl+]
 push af
 ld a, bank(DlgMain)
 ld [$2100], a
 pop af
 ret
Arrow0:
 call $27B7
 ld a, bank(DlgMain)
 ld [$2100], a
 ret
Dialog0End:

 section bank 0, $24C4
VHook:
 ld a, [vCnt]
 and a
 jr z, .none
 ld a, bank(VUpload)
 ld [$2100], a
 call VUpload
 ld a, [$DBAF]
 ld [$2100], a
.none:
 ld a, [wState]
 and $7F
 ret
VScrollA:
 ldh a, [hCGB]
 and a
 jp z, $2716
 ld a, bank(VScroll)
 ld [$2100], a
 call VScroll
 ld a, [$DBAF]
 ld [$2100], a
 ld hl, wState
 inc [hl]
 ret
VScrollB:
 ldh a, [hCGB]
 and a
 jp z, $276A
 ld a, bank(VScroll)
 ld [$2100], a
 call VScroll
 ld a, [$DBAF]
 ld [$2100], a
 ld a, [vScroll]
 ld hl, vSteps
 cp [hl]
 ret c
 jp $267B                 ; back to state 6
; GBC item screen: the Japanese switched the screen off in the middle of a frame; wait for VBlank first
LcdOff:
 ldh a, [$FF40]
 rla
 jr nc, .off
.wait:
 ldh a, [$FF44]
 cp $91
 jr nz, .wait
.off:
 ld a, [$D6FD]
 and $7F
 ldh [$FF40], a
 ldh a, [$FF0F]
 and $FE                   ; this VBlank is over: its interrupt must not come late
 ldh [$FF0F], a
 ret
;#EX
; colour only: anything but a Game Boy Color / Advance shows a notice and stays there
Entry:
 cp $11
 jp z, $0150
 di
 ld a, bank(NoColour)
 ld [$2100], a
 jp NoColour
; the game's own screen-off routine (00:28CB): it waited for line $91 and then wrote LCDC, and any other interrupt
; between the two could push the write out of VBlank. The last look and the write are now one piece.
ScreenOff:
 ldh a, [$FFFF]
 ldh [$FFD2], a
 ldh a, [$FF40]
 rla
 ret nc                    ; off already
.again:
 ldh a, [$FFD2]
 and $FE
 ldh [$FFFF], a
.wait:
 ldh a, [$FF44]
 cp $91
 jr nz, .wait
 xor a
 ldh [$FFFF], a
 ldh a, [$FF44]
 cp $91
 jr nz, .again
 ldh a, [$FF40]
 and $7F
 ldh [$FF40], a
 ldh a, [$FFD2]
 ldh [$FFFF], a
 ret
;#END
; start-up: the Japanese turned the screen on and then copied tiles, which the LCD blocks a third of the
; time (they are loaded again before anything shows). Here the copy comes first.
BootHook:
 ld a, bank(ClearBanks)
 ld [$2100], a
 call ClearBanks
 call $2BCB                ; leaves bank 1 in place
 jp $4110                  ; screen on

 section bank 64, $4000
DlgMain:
 ld a, [$DB95]
 cp 1
 ld a, $7E
 jr nz, .f
 ld a, $7F
.f: ldh [hFill], a
 ld a, [wState]
 and $7F
 cp 1
 jr z, StInit
 cp 5
 ret c
 jp z, StOpen
 cp 6
 jp z, StLine
 cp 7
 jp z, StType
 cp 9
 jp z, StWait
 cp 12
 jp z, $2481
 cp 13
 jp z, StChoice
 cp 14
 jp z, $24A6
 cp 15
 jp z, $23A8
 ret

StInit:                    ; every frame until the box may open
 xor a
 ld [vCnt], a
 ld [vFlags], a
 ld [vEnd], a
 ld [vName], a
 ld [vGRow], a
 ld [vGSet], a
 ld [vGTyped], a
 ld [wPaused], a
 ldh a, [hCGB]
 and a
 call nz, ClearBits
 ; text address from the ID
 ld a, [wDlgLo]
 ld l, a
 ld a, [wDlgHi]
 ld h, a
 ld d, h
 ld e, l
 add hl, hl
 add hl, de
 ld de, TextTable
 add hl, de
 ld a, [hl+]
 ld [vBank], a
 ld a, [hl+]
 ld [vPtr], a
 ld a, [hl]
 ld [vPtr+1], a
 jp $2362

; GBC: work RAM banks 2-7 hold noise at power-on; no stack and no interrupts until bank 1 is back
ClearBanks:
 ldh a, [hCGB]
 and a
 ret z
 ld c, 7
.bank:
 ld a, c
 ldh [$FF70], a
 ld hl, $D000
 xor a
.l:
 ld [hl+], a
 bit 5, h                  ; $E000 reached
 jr z, .l
 dec c
 ld a, c
 cp 1
 jr nz, .bank
 xor a
 ldh [$FF70], a
 ret

; clear the visible part of the bitmap (rows 0-4) and the blank part below it
ClearBits:
 ld a, 6
 ldh [$FF70], a
 ld hl, $D000
 ld b, 80                  ; 80 x 32 = $A00 bytes
 ld a, $FF
.l:
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 ld [hl+], a
 dec b
 jr nz, .l
 xor a
 ldh [$FF70], a
 ret

; the page has turned: move what is still on view to the top of the bitmap, clear the rest
TurnBits:
 ld a, [vSteps]
 cp 5
 jp nc, ClearBits
 add a, $D0
 ld h, a
 ld a, 6
 ldh [$FF70], a
 ld l, 0
 ld de, $D000
 ld b, 160                 ; 5 rows of $100 bytes, 8 at a time
.l:
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc e
 ld a, [hl+]
 ld [de], a
 inc de
 dec b
 jr nz, .l
 xor a
 ldh [$FF70], a
 ret

; ---- opening: one box row per frame, middle first (same order as the Japanese)
OpenRow: db 2, 1, 3, 0, 4
StOpen:
 ld a, [wAnim]
 cp 5
 jr nz, .row
 ld hl, wState
 inc [hl]
 ret
.row:
 ld c, a
 ld b, 0
 ld hl, OpenRow
 add hl, bc
 ld a, [hl]
 ld c, a                   ; box row
 ld hl, wAnim
 inc [hl]
 ld a, 1                   ; column 1 of the screen
 call BoxAddr              ; de = map address of row c, column 1
 ld hl, wReq+1
 ld [hl], d
 inc hl
 ld [hl], e
 inc hl
 ldh a, [hCGB]
 and a
 jr nz, .cgb
 ld a, $51                 ; fill 18
 ld [hl+], a
 ldh a, [hFill]
 ld [hl+], a
 ld [hl], 0
 ret
.cgb:
 ld a, $11
 ld [hl+], a
 ldh a, [hFill]
 ld [hl+], a
 ld a, c
 swap a
 ld b, 16
.t:
 ld [hl+], a
 inc a
 dec b
 jr nz, .t
 ldh a, [hFill]
 ld [hl+], a
 ld [hl], 0
 ld hl, $DC90              ; attributes
 ld a, [wReq]
 ld [hl+], a
 ld [hl], d
 inc hl
 ld [hl], e
 inc hl
 ld a, $11
 ld [hl+], a
 ld a, 1
 ld [hl+], a
 ld a, 9                   ; palette 1, tile bank 1
 ld b, 16
.a:
 ld [hl+], a
 dec b
 jr nz, .a
 ld a, 1
 ld [hl+], a
 ld [hl], 0
 ld a, c                   ; blank the 16 tiles of the row first (same V-blank)
 ld [vRow], a
 xor a
 ld [vCol], a
 inc a
 ld [vRows], a
 ld a, 16
 ld [vCnt], a
 ret

; de = BG map address of box row c, screen column a
BoxAddr:
 ld e, a
 ld d, $98
 ld a, [wState]
 bit 7, a
 ld a, 1                   ; top box: map rows 1-5
 jr z, .top
 ld a, 10                  ; bottom box: map rows 10-14
.top:
 add a, c
 ld l, a
 ld h, 0
 add hl, hl
 add hl, hl
 add hl, hl
 add hl, hl
 add hl, hl
 add hl, de
 ld a, [wBoxHi]
 add a, h
 ld d, a
 ; column wraps inside the row, like the Japanese per-cell table
 ld a, [wBoxLo]
 ld e, a
 and $E0
 ld b, a
 ld a, l
 and $E0
 add a, b
 ld b, a
 jr nc, .nc
 inc d
.nc:
 ld a, e
 add a, l
 and $1F
 or b
 ld e, a
 ret

; ---- state 6: start a page (or, on GB, go on with the next line of the page)
StLine:
 xor a
 ld [vPen], a
 ld hl, vFlags
 bit 0, [hl]
 jr z, StPage
 res 0, [hl]
 ld hl, vLine
 inc [hl]
 call GBNewRow
 jr ToType
StPage:
 xor a
;#EX
 ld [vRush], a
;#END
 ld [vLine], a
 ld [vAcc], a
 ld [vFrame], a
 ld [vEnd], a
 ld [wPaused], a
 ldh a, [hCGB]
 and a
 jr z, .gb
 ld a, [wIdxLo]
 ld hl, wIdxHi
 or [hl]
 call nz, TurnBits
 jr .hdr
.gb:                       ; (vGTyped shares its byte with vSteps)
 xor a
 ld [vGTyped], a
 call GBNewRow
.hdr:
 call Fetch
 and $0F
 ld [vLines], a
 call Fetch
 ld [vG], a
 call Fetch
 ld [vF], a
 call Fetch
 ld [vCells], a
ToType:
 call LineY
 ld hl, wState
 inc [hl]
 ret

LineY:                     ; vY = y of the current line inside the box
 ld a, [vLines]
 dec a
 ld b, a
 add a, a
 add a, b
 ld b, a
 ld a, [vLine]
 add a, b
 ld c, a
 ld b, 0
 ld hl, LineYTab
 add hl, bc
 ld a, [hl]
 ld [vY], a
 ret
; 1, 2 lines: the Japanese rows; 3 lines: 12 px apart; 4: one line under the last line of the page before
LineYTab:
;#DX
 db 8, 24, 24, 8, 24, 24, 4, 16, 28, 24, 24, 24
;#EX
 db 6, 22, 22, 6, 22, 22, 2, 14, 26, 22, 22, 22      ; top row of the letters; every line covers two rows of tiles
;#END

GBNewRow:                  ; clear the composing ring
 ldh a, [hCGB]
 and a
 ret nz
 ld hl, gRing
 ld b, 32
 ld a, $FF
.l:
 ld [hl+], a
 dec b
 jr nz, .l
 ret

Fetch:                     ; next text byte in a
 ld hl, vPtr
 ld a, [hl+]
 ld h, [hl]
 ld l, a
 call ReadByte
 ld b, a
 ld a, l
 ld [vPtr], a
 ld a, h
 ld [vPtr+1], a
 ld a, b
 ret

; ---- state 7: typing
StType:
 ld a, [vCnt]
 and a
 ret nz                    ; last upload still pending
 xor a
 ld [vRows], a
;#EX
; steps in this frame: 4 once A or B has been pressed, else by the message speed (both as in the Oracle games)
 ldh a, [hBtn]
 and $30
 jr z, .nr
 ld a, 1
 ld [vRush], a
.nr:
 ld b, 4
 ld a, [vRush]
 and a
 jr nz, .steps
 ld a, [vSpeed]
 and 7
 ld c, a
 ld b, 0
 ld hl, .speeds
 add hl, bc
 ld a, [vTick]
 add a, [hl]
 ld b, a
 and 7
 ld [vTick], a
 ld a, b
 srl a
 srl a
 srl a
 ret z
 ld b, a
.steps:
 push bc
 call .step
 pop bc
 ld a, [vEnd]
 cp $0A
 jr z, .drawn              ; the new line begins next frame
 dec b
 jr nz, .steps
 jr .drawn
.speeds: db 8, 5, 6, 8, 11, 16, 8, 8
.step:
 ld a, [vFrame]
 cp $FF
 jr z, .nf
 inc a
 ld [vFrame], a
.nf:
 call Beat
 ld a, [vAcc]
 ld hl, vG
 add a, [hl]
 ld [vAcc], a
.draw:
 ld a, [vEnd]
 and a
 ret nz
 ld a, [vAcc]
 ld hl, vF
 cp [hl]
 ret c
 sub [hl]
 ld [vAcc], a
 call DrawNext
 ld a, [vEnd]
 cp $0A                    ; a new line begins next frame
 jr nz, .draw
 ret
;#END
;#DX
 ld a, [vFrame]
 cp $FF
 jr z, .nf
 inc a
 ld [vFrame], a
.nf:
 call Beat
 ld a, [vAcc]
 ld hl, vG
 add a, [hl]
 ld [vAcc], a
.draw:
 ld a, [vEnd]
 and a
 jr nz, .drawn
 ld a, [vAcc]
 ld hl, vF
 cp [hl]
 jr c, .drawn
 sub [hl]
 ld [vAcc], a
 call DrawNext
 ldh a, [hCGB]
 and a
 jr z, .drawn              ; GB: one letter per frame
 ld a, [vEnd]
 cp $0A                    ; a new line begins next frame
 jr nz, .draw
;#END
.drawn:
 ldh a, [hCGB]
 and a
 jr z, .noup
 ld a, [vRows]
 and a
 jr z, .noup
 ld a, [vPen]
 dec a
 srl a
 srl a
 srl a
 ld hl, vCol
 sub [hl]
 inc a
 ld [vCnt], a
.noup:
 ld a, [vEnd]
 and a
 ret z
 cp $0A
 jr z, NewLine
 ld b, a
;#EX
 ld a, [vRush]
 and a
 jr nz, .due
;#END
 ld a, [vFrame]
 ld hl, vF
 cp [hl]
 ret c                     ; the page is typed early: keep the Japanese duration
;#EX
.due:
;#END
 ld a, b
 cp $0C
 jr z, .page
 cp $0E
 jr z, .ask
 ld a, [wState]            ; end of the text
 and $F0
 or $0C
 ld [wState], a
 ret
.ask:
 call Fetch                ; pointer columns of the two answers
 ld [vG], a
 call Fetch
 ld [vF], a
 ld a, [wState]
 and $F0
 or $0D
 ld [wState], a
 ld a, $15
 ldh [$FFF2], a
 ret
.page:                     ; the counter stands at the end of the 32 cells
 ld a, [wIdxLo]
 and $1F
 jr z, .full
 ld a, [wIdxLo]
 or $1F
 add a, 1
 ld [wIdxLo], a
 ld a, [wIdxHi]
 adc a, 0
 ld [wIdxHi], a
.full:
 ld a, [wState]
 and $F0
 or $09
 ld [wState], a
 ret

NewLine:
 xor a
 ld [vEnd], a
 ldh a, [hCGB]
 and a
 jr z, .gb
 xor a
 ld [vPen], a
 ld hl, vLine
 inc [hl]
 jp LineY
.gb:
 ld hl, vGTyped
 inc [hl]
 ld a, [vGRow]
 and a
 jr nz, .scroll
 inc a                     ; upper row done: the lower one is free
 ld [vGRow], a
 ld [vGSet], a
 xor a
 ld [vPen], a
 ld hl, vLine
 inc [hl]
 jp GBNewRow
.scroll:
 ld hl, vFlags
 set 0, [hl]
 ld a, [vGTyped]
 cp 2
 jr c, .now
 xor a
 ld [vGTyped], a
 ld [wPaused], a
 ld a, [wState]
 and $F0
 or $09                    ; both rows are full: wait for the button
 ld [wState], a
 ret
.now:
 jp GoScroll

; the Japanese counter goes up once per cell, a cell takes two frames; the voice follows it
Beat:
 ld a, [vFrame]
 rrca
 ret c
 ld hl, vCells
 ld a, [wIdxLo]
 and $1F
 jr nz, .in
 ld a, [vFrame]
 cp 4
 ret nc                    ; 32 cells already counted
 xor a
.in:
 cp [hl]
 ret nc
 ld hl, vFlags
 bit 1, [hl]
 jr z, .quiet
 res 1, [hl]
 ld a, [wVoice]
 ld d, a
 ld e, $01
 cp $0F
 jr z, .v
 ld e, $07
 cp $19
 jr z, .v
 ld e, $03
.v:
 ld a, [wIdxLo]
 add a, 4
 and e
 jr nz, .quiet
 ld a, d
 ldh [$FFF3], a
.quiet:
 ld a, [wIdxLo]
 add a, 1
 ld [wIdxLo], a
 ld a, [wIdxHi]
 adc a, 0
 ld [wIdxHi], a
 ret

; draw one letter (spaces and positions on the way are free); vEnd is set at a line / page / text end
DrawNext:
 ld a, [vName]
 and a
 jr nz, NameChar
 call Fetch
 cp $20
 jr z, .space
 jr nc, .glyph
 cp $05
 jr z, .name
 cp $06
 jr z, .pos
 jr c, .arrow
;#EX
 cp $07
 jr z, .thin
;#END
 ld [vEnd], a
 ret
;#EX
.thin:                     ; space of 2 pixels, in lines that need every one
 ld a, [vPen]
 add a, 2
 jr .move
;#END
.space:
 ld a, [vPen]
 add a, 3
.move:
 call SetPen
 jr DrawNext
.pos:
 call Fetch
 jr .move
.name:
 ld a, 1
 ld [vName], a
 jr NameChar
.arrow:                    ; 1-4 = arrows
 add a, 25
 jr DrawIcon
.glyph:
 bit 7, a
 jr z, DrawGlyph
 and $7F
DrawIcon:                  ; 8x8 picture, a = number
 ld l, a
 ld h, 0
;#EX
 add hl, hl
 add hl, hl
 ld d, h
 ld e, l
 add hl, hl
 add hl, hl
 add hl, de                ; 20 bytes each
;#DX
 add hl, hl
 add hl, hl
 add hl, hl
 add hl, hl
;#END
 ld de, Icons
 add hl, de
 ld d, h
 ld e, l
 ld a, 9                   ; one pixel of air after it
 ld c, $FF                 ; mask of a full row
 jp Blit

NameChar:                  ; the player's name, or "Thief" once something was stolen
 ld c, a
 ld b, 0
 ld hl, $DB4F-1
 ld a, [$DB6E]
 and a
 jr z, .own
 ld hl, Thief-1
.own:
 add hl, bc
 ld a, c
 inc a
 cp 6
 jr c, .more
 xor a
.more:
 ld [vName], a
 ld a, [hl]
 cp $21
 jr nc, DrawGlyph
 cp $20
 jr z, .sp
 ld a, [vName]
 and a
 jr z, .end
 ld b, a
.look:                     ; a blank inside the name is a space
 inc hl
 ld a, [hl]
 and a
 jr nz, .sp
 inc b
 ld a, b
 cp 6
 jr nz, .look
.end:
 xor a                     ; blank cells after the name are not shown
 ld [vName], a
 jp DrawNext
.sp:
 ld a, [vPen]
 add a, 3
 call SetPen
 jp DrawNext
Thief: db "Thief"

DrawGlyph:                 ; a = character $21-$7F
 cp $80
 ret nc
 sub $20
 ld c, a
 ld b, 0
 ld hl, Widths
 add hl, bc
 ld a, [hl]
 and a
 ret z
 push af
 ld h, 0
 ld l, c
;#EX
 add hl, hl
 ld d, h
 ld e, l
 add hl, hl
 add hl, hl
 add hl, de                ; 10 bytes each
;#DX
 add hl, hl
 add hl, hl
 add hl, hl
;#END
 ld de, Font
 add hl, de
 ld d, h
 ld e, l
 pop af
 ld c, 0                   ; 1bpp
; ---- draw 8 rows from de at the pen, advance the pen by a. c = 0: letter (1bpp), $FF: picture (2bpp)
Blit:
 push af
 ld hl, vFlags
 set 1, [hl]
 ld a, [vRows]             ; first letter of this frame: remember where it starts
 and a
 jr nz, .dirty
 ld a, [vPen]
 srl a
 srl a
 srl a
 ld [vCol], a
.dirty:
 ld a, [vY]
 ld b, a
 srl a
 srl a
 srl a
 ld [vRow], a
;#EX
 ld a, 2
;#DX
 ld a, b
 and 7
 ld a, 1
 jr z, .one
 inc a
.one:
;#END
 ld [vRows], a
 ld a, [vPen]
 and 7
 ld b, a                   ; b = shift
 push bc
 push de
 call Target               ; hl = first tile row
 call Half
 pop de
 pop bc
 ld a, b
 and a
 jr z, .nospill
 ld a, 8
 sub b
 ld b, a
 set 7, b                  ; shift left: the part in the next tile
 call Target2
 call Half
.nospill:
 ldh a, [hCGB]
 and a
 call z, GBUpload
 pop bc
 ld a, [vPen]
 add a, b
SetPen:                    ; pen = a
 ld b, a
 ld a, [vPen]
 ld c, a
 ld a, b
 ld [vPen], a
 ldh a, [hCGB]
 and a
 ret nz
 jr GBAdvance

Target:                    ; tile row under the pen
 ld a, [vPen]
 srl a
 srl a
 srl a
 jr TargetCol
Target2:
 ld a, [vPen]
 srl a
 srl a
 srl a
 inc a
TargetCol:
 ld l, a
 ldh a, [hCGB]
 and a
 jr z, .gb
 ld a, l
 swap a
 ld l, a
 ld a, [vY]
 ld h, a
 and 7
 add a, a
 or l
 ld l, a
 ld a, h
 srl a
 srl a
 srl a
 add a, $D0
 ld h, a
 ret
.gb:
 ld a, l
 and 1
 swap a
 add a, low(gRing)
 ld l, a
 ld h, high(gRing)
 ret

; 8 rows from de into the bitmap at hl; b = shift (bit 7: left), c = 0 letter / $FF picture
; (the stack is in the switched bank too, so the bank changes only inside this routine)
Half:
 ldh a, [hCGB]
 and a
 jr z, .go
 ld a, 6
 ldh [$FF70], a
.go:
;#EX
 ld a, 10
;#DX
 ld a, 8
;#END
.row:
 push af
 ld a, c
 and a
 jr nz, .pic
 ld a, [de]
 inc de
 call Shift
 cpl
 push bc
 ld b, a
 and [hl]
 ld [hl+], a
 ld a, b
 pop bc
 and [hl]
 ld [hl+], a
 jr .next
.pic:
 ld a, $FF
 call Shift
 cpl
 push bc
 and [hl]
 ld [hl], a
 pop bc
 ld a, [de]
 inc de
 call Shift
 or [hl]
 ld [hl+], a
 ld a, $FF
 call Shift
 cpl
 and [hl]
 ld [hl], a
 ld a, [de]
 inc de
 call Shift
 or [hl]
 ld [hl+], a
.next:
 ldh a, [hCGB]
 and a
 jr z, .nowrap
 ld a, l
 and $0F
 jr nz, .nowrap
 ld a, l                   ; next row of tiles: 256 bytes on, 16 back
 add a, $F0
 ld l, a
 jr nc, .nowrap
 inc h
.nowrap:
 pop af
 dec a
 jr nz, .row
 ldh a, [hCGB]
 and a
 ret z
 xor a
 ldh [$FF70], a
 ret
Shift:
 push bc
 bit 7, b
 jr nz, .left
 inc b
 jr .r
.rl: srl a
.r: dec b
 jr nz, .rl
 pop bc
 ret
.left:
 res 7, b
.ll: add a, a
 dec b
 jr nz, .ll
 pop bc
 ret

; ---- GB / SGB: send the one or two tiles under the letter, and their map cells
GBUpload:                  ; tiles by our own fast copy (vCnt of them), cells by a request
 ld a, [vPen]
 srl a
 srl a
 srl a
 ld [vCol], a
 ld hl, gOut
 call GBTile
 ld a, [vGSet]
 ld [vRow], a
 ld a, 1
 ld [vCnt], a
 ld c, 0
 ld a, [vPen]
 and 7
 jr z, .cells              ; at most 8 wide, so one tile
 ld a, [vCol]
 inc a
 cp 16
 jr nc, .cells
 call GBTile
 ld a, 2
 ld [vCnt], a
 ld c, 1
.cells:
 push bc
 ld a, [vGRow]
 add a, a
 inc a
 ld c, a                   ; box row 1 or 3
 ld a, [vPen]
 srl a
 srl a
 srl a
 add a, 2
 call BoxAddr
 pop bc
 ld hl, wReq+1
 ld [hl], d
 inc hl
 ld [hl], e
 inc hl
 ld a, c
 ld [hl+], a
 ld a, [vPen]
 srl a
 srl a
 srl a
 ld b, a
 ld a, [vGSet]
 swap a
 add a, $D0
 add a, b
 ld [hl+], a
 inc a
 bit 0, c
 jr z, .end
 ld [hl+], a
.end:
 ld [hl], 0
 ret
GBTile:                    ; tile column a of the composing ring to hl
 and 1
 swap a
 add a, low(gRing)
 ld e, a
 ld d, high(gRing)
 ld b, 16
.l:
 ld a, [de]
 inc de
 ld [hl+], a
 dec b
 jr nz, .l
 ret
GBAdvance:                 ; c = old pen, b = new pen: clear the tiles the pen has left behind
 ld a, b
 srl a
 srl a
 srl a
 ld b, a
 ld a, c
 srl a
 srl a
 srl a
 cp b
 ret z
 inc a
 cp b
 jp nz, GBNewRow           ; more than one tile on: both
 dec a
 and 1
 swap a
 add a, low(gRing)
 ld l, a
 ld h, high(gRing)
 ld b, 16
 ld a, $FF
.l:
 ld [hl+], a
 dec b
 jr nz, .l
 ret

; ---- state 9: page full, wait for A / B
StWait:
 ld a, [vCnt]
 and a
 ret nz
 ld a, [wPaused]
 and a
 jr nz, .told
 inc a
 ld [wPaused], a
 ld a, $15
 ldh [$FFF2], a
.told:
 call Arrow0
 ldh a, [hBtn]
 bit 4, a
 jr nz, .next
 bit 5, a
 ret z
 ld a, [$DB95]             ; B closes the box where the Japanese allows it
 cp 7
 jp z, $2788
 ld a, [wDlgLo]
 ld e, a
 ld a, [wDlgHi]
 ld d, a
 ld hl, SkipTable
 add hl, de
 ld a, [hl]
 and a
 jp z, $2788
.next:
 ldh a, [hCGB]
 and a
 jr nz, GoScroll
 ld a, [vGRow]
 and a
 jr nz, GoScroll
 inc a
 ld [vGRow], a
 ld [vGSet], a
GoScroll:
 xor a
 ld [vScroll], a
 ldh a, [hCGB]
 and a
 jr z, .gb
 ld hl, vPtr               ; the next page's header says how far to turn
 ld a, [hl+]
 ld h, [hl]
 ld l, a
 call ReadByte
 swap a
 and $0F
 ld [vSteps], a
 jr .go
.gb:
 ld a, [vGSet]
 xor 1
 ld [vGSet], a
.go:
 ld a, [wState]
 and $F0
 or $0A
 ld [wState], a
 ret

; ---- state 13: choice
StChoice:
 ldh a, [hBtn]
 bit 4, a
 jp nz, $248D
 and $03
 jr z, .cur
 ld hl, wChoice
 ld a, [hl]
 inc a
 and 1
 ld [hl], a
 ld a, $0A
 ldh [$FFF2], a
.cur:
 ldh a, [$FFE7]
 and $10
 ret z
 ld a, [vY]                ; the pointer stands beside the last line
;#EX
 sub 23
;#DX
 sub 24
;#END
 ld c, a
 ldh a, [hCGB]
 and a
 jr nz, .y
 ld c, 0
 ld a, [vGRow]
 and a
 jr nz, .y
 ld c, $F0
.y:
 ld a, [wState]
 bit 7, a
 ld a, $30
 jr z, .top
 ld a, $78
.top:
 add a, c
 ld b, a
 ld a, [$DB95]
 cp 1
 jr z, .ending
 ld hl, $C018
 ld [hl], b
 inc hl
 call .x
 ld a, $3E
 ld [hl+], a
 ld [hl], 0
 ret
.ending:
 ld a, b
 ld hl, $FF97
 sub [hl]
 ld hl, $C000
 ld [hl+], a
 call .x
 ld a, $9E
 ld [hl+], a
 ld [hl], 0
 ret
.x:
 ld a, [wChoice]
 rrca
 ld a, [vG]
 jr nc, .w
 ld a, [vF]
.w:
 ld [hl+], a
 ret

; ---- V-blank side (GBC)
VUpload:
 ldh a, [hCGB]
 and a
 jr z, GBFast
 ld a, 1
 ldh [$FF4F], a
 ld a, [vCol]
 cp 16
 jr nc, .off
 ld b, a
 ld a, [vCnt]
 ld c, a
 add a, b
 cp 17
 jr c, .fit                ; never past the right edge
 ld a, 16
 sub b
 ld c, a
.fit:
 swap b
 dec c
 ld a, [vRow]
 ld d, a
 ld a, [vRows]
 ld e, a
 ld a, 6
 ldh [$FF70], a
.row:
 ld a, d
 add a, $D0
 ldh [$FF51], a
 ld a, b
 ldh [$FF52], a
 ld a, d
 add a, $10
 ldh [$FF53], a
 ld a, b
 ldh [$FF54], a
 ld a, c
 ldh [$FF55], a
 inc d
 dec e
 jr nz, .row
.off:
 xor a
 ldh [$FF4F], a
 ldh [$FF70], a
 ld [vCnt], a
 ld [vRows], a
 ret
GBFast:                    ; 100 cycles a tile; the game's own request code takes 260
 ld a, [vRow]
 add a, $8D
 ld d, a
 ld a, [vCol]
 swap a
 ld e, a
 ld hl, gOut
 ld a, [vCnt]
 ld b, a
.t:
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 ld a, [hl+]
 ld [de], a
 inc de
 dec b
 jr nz, .t
 xor a
 ld [vCnt], a
 ret
VScroll:                   ; the page moves up one tile: five steps clear the box
 ld a, 1
 ldh [$FF4F], a
 ld hl, vScroll
 inc [hl]
 ld a, [hl]
 add a, $D0
 ldh [$FF51], a
 ld a, 6
 ldh [$FF70], a
 xor a
 ldh [$FF52], a
 ld a, $10
 ldh [$FF53], a
 xor a
 ldh [$FF54], a
 ld a, 79
 ldh [$FF55], a
 xor a
 ldh [$FF4F], a
 ldh [$FF70], a
 ld a, [vSteps]            ; 2, 3 or 5 steps in the time of the Japanese two
 cp 5
 ld a, 1
 jr nc, .d
 ld a, [vSteps]
 cp 3
 ld a, 4
 jr z, .d
 ld a, 8
.d:
 ld [wDelay], a
 ret
;#EX
; ---- the notice on machines without colour (nothing of the game has run yet; interrupts are off)
NoColour:
 ld sp, $DFFF
 ldh a, [$FF40]
 rla
 jr nc, .off
.wait:
 ldh a, [$FF44]
 cp $91
 jr nz, .wait
 xor a
 ldh [$FF40], a
.off:
 xor a
 ldh [$FF42], a
 ldh [$FF43], a
 ldh [$FF26], a            ; sound off
 ld hl, $8000
 ld de, NoticeTiles
 ld bc, NoticeMap-NoticeTiles
.t:
 ld a, [de]                ; 1 bit per pixel
 inc de
 ld [hl+], a
 ld [hl+], a
 dec bc
 ld a, b
 or c
 jr nz, .t
 ld hl, $9800
 ld b, 18
.r:
 ld c, 20
.c:
 ld a, [de]
 inc de
 ld [hl+], a
 dec c
 jr nz, .c
 ld a, l
 add a, 12
 ld l, a
 jr nc, .n
 inc h
.n:
 dec b
 jr nz, .r
 ld a, $E4
 ldh [$FF47], a
 ld a, $91
 ldh [$FF40], a
.stay:
 jr .stay
;#END
