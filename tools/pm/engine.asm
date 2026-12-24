; English text engine (SM83).  Lives in its own ROM bank; text is read from any bank through
; the home routine Fetch.  Assembled by tools/pm/asm.py with the addresses of each game.
;
; All letters are drawn at run time, each as wide as it is, into tiles that are not in use.
; hl = position on the screen (behind the last tile), b = columns left in the row, de = text, hTB = bank of the text
; hFL  bit 0: letter parity (the pause comes after every second letter), bit 1: menu mode,
;      bit 3: the text before has been read, the box may move up
; hTL  columns of pixels used in the last tile, 8 = full (more: a space behind it)
; hLSL/hLSH  start of the line (menu mode)
; W..  work area at the bottom of the stack
WBUF = W                ; 8 rows of the last tile
WDIRTY = W+8            ; they are not in video RAM yet
WCUR = W+9              ; number of the last tile
WRING = W+10            ; the tile given out last
WNATIVE = W+11          ; not 0: a keyboard is on the screen (2: or will be soon), the letters of the font keep their tiles
WFOLLOW = W+12          ; width of the letters that follow the string being printed, up to the next space
WMODE = W+13            ; text box: 0 two lines, 1 four rows
WUSED = W+14            ; 13 bytes: tiles 80-e2 in use
WNUM = W+27             ; 12 letters for numbers
WTL = W+39              ; hTL at the end of the text before
WNPOS = W+40            ; where a number was printed
WNFLAG = W+42           ; bit 6 or 7 (zeros in front): it stands at the left of its columns
WEXTRA = W+47           ; tiles 00-5f: one behind the last that is in use (see Extra)
WPLANES = W+43          ; for both planes of a tile: columns that depend on the letter, colour behind it
;
; codes in a text: 00 xx extended command, 01-0F commands, 10-1F xx names, 20/21 xx xx text
; number, 22 xx short text number, 25 xx the same for the text box, 23-FF letters and groups of letters, 50 end

  jp Entry
  jp Redraw
Entry:                  ; from Hook: de = a code in the bank hTB, hl = position; returns de behind it
  call Planes
  call Fetch
  cp $80
  jp nc,Raw
  cp cNAT
  jp z,Letters8
  cp cSNL
  jr z,.snl
  cp cT
  jr c,.name
  cp cNOP
  ret z
  cp cW+1
  jr nc,.name
  push af
  call Fetch
  ld c,a
  pop af
  cp cV
  jr z,.short
  cp cW
  jr z,.short
  push af
  call Fetch
  ld b,a
  pop af
  jr .go
.short:
  push af
  ld a,c                ; one byte index
  add <SHORTBASE
  ld c,a
  ld a,>SHORTBASE
  adc 0
  ld b,a
  pop af
.go:
  push de
  cp cT
  jr z,.box
  cp cW
  jr z,.box
  call MenuText
  jr .end
.box:
  call BoxText
.end:
  call Done
  pop de
  ret
.snl:                   ; next row of the screen, column 2
  call ToEdge
  ld a,b
  add 3
  ld c,a
  ld b,0
  add hl,bc
  ret
.name:                  ; a name code, or an old one byte word
  ld b,a
  cp $10
  jr c,.n
  cp $20
  jr nc,.n
  call Fetch            ; name codes have a parameter
  ld c,a
.n:
  push de
  ld a,2
  ldh [hFL],a
  call SetLine
  push hl
  ld a,b
  call Resolve1         ; the parameter is in c
  jr c,.none
  call Source
  pop hl
  ld b,99
  call Print
  jr .end
.none:
  pop hl
  jr .end
Done:
  ldh a,[hTL]
  ld [WTL],a
  jp Flush
Join:                   ; go on in the last tile of the text before, if that is what stands in front of hl
  dec hl
  ld a,[WCUR]
  cp [hl]
  inc hl
  ret nz
  ld a,[WTL]
  ldh [hTL],a
  ret
Letters8:               ; letters of the font, one to a column of the screen
  ld a,[WNATIVE]
  or a
  call z,LoadLetters
  ld a,2
  ld [WNATIVE],a
.l:
  call Fetch
  cp $7f
  jr c,.e
  ld [hl+],a
  jr .l
.e:
  dec de
  ret
Raw:                    ; letters that stand in RAM: a name that was typed
  push af
  ld a,2
  ldh [hFL],a
  call SetLine
  ld b,99
  pop af
.l:
  call PutChar
  call Fetch
  cp $7f
  jr c,.e
  cp $e3
  jr nc,.sign
.l1:
  jr .l
.sign:
  cp $e6                ; ? ! . and digits
  jr c,.e
  cp $e9
  jr c,.l1
  cp $f6
  jr nc,.l1
.e:
  dec de
  jp Done
LoadLetters:            ; the letters 80-c0 of the font: other texts were drawn into their tiles
  push hl
  push de
  push bc
  ldh a,[hTB]
  push af
  ld a,FONTBANK
  ldh [hTB],a
  ld de,FONTADR
  ld hl,$8800
  ld bc,520
.l:
  push bc
  call Fetch
  ld c,a
.w:
  ldh a,[$41]
  and 2
  jr nz,.w
  ld a,c
  ld [hl+],a
  ld [hl-],a
  ldh a,[$41]
  and 2
  jr nz,.w
  inc hl
  inc hl
  pop bc
  dec bc
  ld a,b
  or c
  jr nz,.l
  pop af
  ldh [hTB],a
  pop bc
  pop de
  pop hl
  ret
ToEdge:                 ; b = columns from hl to column 18 of the screen
  push hl
  ld a,h
  sub SCRHI
  ld h,a
  ld a,l
  sub $a0
  ld l,a
  jr nc,.s
  dec h
.s:                     ; hl = place on the screen
  ld b,19
.l:
  ld a,l
  sub 20
  ld l,a
  jr nc,.l
  dec h
  bit 7,h
  jr z,.l
  add 20                ; column
  cpl
  inc a
  add b
  ld b,a
  pop hl
  ret
SetLine:
  ld a,8
  ldh [hTL],a
  xor a
  ld [WFOLLOW],a
  ld a,l
  ldh [hLSL],a
  ld a,h
  ldh [hLSH],a
  ret
MenuText:
  ld a,2
  ldh [hFL],a
  call SetLine
  push hl
  call LookUp
  call Source
  pop hl
  ld b,99
  jp Print
BoxText:
  xor a
  ldh [hFL],a
  call SetLine
  push hl
  call LookUp
  call Source
  pop hl
  ld a,l
  cp <ROW1
  jr nz,.a
  xor a                 ; a new page has two lines, if the text does not begin with 00 04
  ld [WMODE],a
.a:
  ld a,[WMODE]
  or a
  call nz,Rows4
  push de
  call Fetch
  ld b,a
  call Fetch
  cp 4
  jr nz,.b
  ld a,b
  or a
  jr nz,.b
  inc sp
  inc sp
  call Rows4
  jr .c
.b:
  pop de
.c:
  call ColsLeft
  ld a,b
  cp 17
  jp nc,Print
  or a                  ; goes on behind another text: the first word may need a new line
  jr z,.nl
  call Join
  call Measure
  or a
  jp z,Print
  call Fits
  jp nc,Print
.nl:
  call NewLine
  jp Print
Rows4:                  ; four rows in the text box
  ld a,1
  ld [WMODE],a
  ld a,l
  cp <ROW1
  jr nz,.a
  ld l,<ROW0
  ret
.a:
  cp <ROW3
  ret nz
  ld l,<ROW2
  ret
Source:                 ; text = hl in bank c
  ld d,h
  ld e,l
  ld a,c
  ldh [hTB],a
  ret
LookUp:                 ; bc = text number -> hl = address, c = bank; keeps de and hTB
  push de
  ldh a,[hTB]
  push af
  ld a,INDEXBANK
  ldh [hTB],a
  ld a,b                ; the index has 5120 entries to a bank
  sub $14
  jr c,.f
  ld b,a
  ldh a,[hTB]
  inc a
  ldh [hTB],a
.f:
  ld h,b
  ld l,c
  add hl,hl
  add hl,bc
  ld bc,INDEX
  add hl,bc
  ld d,h
  ld e,l
  call Fetch
  ld l,a
  call Fetch
  ld h,a
  call Fetch
  ld c,a
  pop af
  ldh [hTB],a
  pop de
  ret
ColsLeft:
  ldh a,[hFL]
  and 2
  ld b,99
  ret nz
  ld a,[WMODE]
  or a
  ld a,l
  jr z,.wide
  ld b,<ROW0+18
  cp <ROW1-1
  jr c,.b
  ld b,<ROW1+18
  cp <ROW2-1
  jr c,.b
  ld b,<ROW2+18
  cp <ROW3-1
  jr c,.b
.last:
  ld b,<ROW3+LASTROW    ; Generation 1: the last column of the last row belongs to the arrow
.b:
  ld a,b
  sub l
  ld b,a
  ret
.wide:
  ld b,<ROW1+18
  cp <ROW2-1
  jr c,.b
  jr .last

Print:                  ; print the text at de until its end
  call Fetch
  cp $50
  ret z
  cp $23
  jr nc,.char
  call Control
  jr Print
.char:
  call PutCode
  jr Print

PutCode:                ; one letter, or one group of letters (a space or hyphen only at its end)
  push de
  ld e,a
  ld d,>EXPHI
  ld a,[de]
  or a
  jr z,.one
  push af
  dec d                 ; EXPLO
  ld a,[de]
  ld e,a
  pop af
  ld d,a
.loop:
  ld a,[de]
  inc de
  cp $50
  jr z,.end
  cp $7f
  jr z,.last
  cp cHYPHEN
  jr z,.last
  call PutLetter
  jr .loop
.end:
  pop de
  ret
.one:
  ld a,e
.last:
  pop de
PutChar:
  cp $7f
  jr z,Space
  cp cHYPHEN
  jp nz,PutLetter
  call PutLetter
  ldh a,[hFL]
  bit 1,a
  ret nz
  call Measure
  or a
  ret z                 ; nothing follows
  call Fits
  ret nc
  jp NewLine
Space:
  ldh a,[hFL]
  bit 1,a
  jr nz,.put
  call Measure
  or a
  jr z,.put             ; a command follows
  add SPACE
  call Fits
  jp c,NewLine
.put:
  ldh a,[hTL]
  add SPACE
  ldh [hTL],a
  jr Tick
HardSpace:              ; a whole column
  call Flush
  ld a,8
  ldh [hTL],a
  ld a,$7f
  ld [hl+],a
  dec b
Tick:                   ; the pause after every second letter
  ldh a,[hFL]
  xor 1
  ldh [hFL],a
  bit 1,a
  ret nz
  rrca
  ret c
  call Flush
  jp LETTERDELAY
Fits:                   ; a = width with the space behind it; carry: does not fit into the row
  push bc
  ld c,a
  ld a,b
  add a
  add a
  add a
  add 25
  ld b,a
  ldh a,[hTL]
  sub b
  cpl
  inc a                 ; columns of pixels left + 1 + 16
  ld b,a
  ld a,c
  add 16
  ld c,a
  ld a,b
  cp c
  pop bc
  ret

Measure:                ; a = width of what follows from de up to the next space, command or end of the text
  push hl
  push bc
  push de
  ld b,0
  call MeasureRaw
  ld a,b
  pop de
  pop bc
  pop hl
  ret c
  push hl
  ld h,a
  ld a,[WFOLLOW]
  add h
  pop hl
  ret
MeasureRaw:             ; adds to b; carry = a space or command was reached
  call Fetch
  cp $50
  ret z
  cp $23
  jr c,.ctl
  ld h,>LENTAB
  ld l,a
  ld a,[hl]
  add a
  jr c,.brk
  srl a
  add b
  ld b,a
  jr MeasureRaw
.brk:
  srl a
  add b
  ld b,a
  scf
  ret
.ctl:
  cp 4
  jr nc,.a
  or a
  jr z,.ext
.end:
  scf                   ; new line, page
  ret
.ext:
  call Fetch
  cp xSTRINGS
  jr nc,.sub
  cp 5
  jr z,.kern
  cp 4
  jr z,MeasureRaw
  jr .end
.kern:
  dec b
  jr MeasureRaw
.sub:
  ld h,a
  ld a,$ff
  jr .str
.a:
  cp 5
  jr z,.num
  cp 6
  jr z,.bcd
  cp 7
  jr z,.end
  cp $f
  jr z,.end
  cp $e
  jr nz,.str
  ld a,b                ; a / an
  add 8
  ld b,a
  jr .end
.num:
  call .digits
  add b
  ld b,a
  jp MeasureRaw
.bcd:
  call .digits
  add a
  add b
  ld b,a
  jp MeasureRaw
.digits:
  inc de
  inc de
  call Fetch
  and $f
  add a
  add a
  ret
.str:
  push bc
  call Resolve
  ld a,c
  pop bc
  ld c,a
  ldh a,[hTB]
  push af
  push de
  call Source
  call MeasureRaw
  pop de
  jr c,.t
  pop af
  ldh [hTB],a
  jp MeasureRaw
.t:
  pop af
  ldh [hTB],a
  scf
  ret

; ---- strings ----
Resolve:                ; a = code (ff: extended string h) with its parameters at de -> hl, c = bank
  cp $ff
  jp z,Resolve1__ext
  cp $10
  jp c,Resolve1__cmd
  push af
  cp $20
  jr c,.p1
  cp cV
  jr z,.short
  call Fetch
  ld c,a
  call Fetch
  ld b,a
  pop af
  jp LookUp
.short:
  call Fetch
  add <SHORTBASE
  ld c,a
  ld a,>SHORTBASE
  adc 0
  ld b,a
  pop af
  jp LookUp
.p1:
  call Fetch
  ld c,a
  pop af
Resolve1:               ; a = code, c = parameter; carry: nothing to print
  cp $10
  jr c,.none
  cp $20
  jr nc,.old
  bit 3,a
  jr z,.b
  push af
  ld a,c
  cpl
  ld c,a
  pop af
.b:
  and 7
  add a
  ld hl,NAMETABS
  add l
  ld l,a
  jr nc,.c
  inc h
.c:
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  ld b,0
  add hl,bc
  add hl,bc
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  ld c,NAMEBANK
  or a
  ret
.ext:
  ld a,h
  sub xSTRINGS
  ld l,a
  jr .extgo
.old:                   ; one byte words of the Japanese engine
  cp $5a
  ld b,$a
  jr z,.cm
  cp $59
  ld b,$c
  jr nz,.oldw
.cm:
  ld a,b
  jr .cmd
.oldw:
  ld hl,OLDWORDS
.ol:
  ld b,a
.o2:
  ld a,[hl+]
  or a
  jr z,.none
  cp b
  jr z,.ptr
  inc hl
  inc hl
  jr .o2
.none:
  scf
  ret
.extgo:
  ld h,0
  add hl,hl
  ld bc,EXTSTR
  add hl,bc
.ptr:
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  ld a,[hl]
  cp 3                  ; a routine that finds the string
  jr nz,.here
  inc hl
  jp hl
.found:
.here:
  ld c,ENGINEBANK
  or a
  ret
.cmd:
  cp 4
  jr z,.ram
  cp 8
  ld hl,wPLAYER
  jr z,.here
  cp 9
  ld hl,wRIVAL
  jr z,.here
  ; 0a/0b <USER> at the start / inside of a sentence, 0c/0d <TARGET>
  sub $a
  ld c,a
  ldh a,[hTURN]
  bit 1,c
  jr z,.u
  xor 1
.u:
  or a
  ld hl,wMYMON
  jr z,.here
  ld hl,sTHEENEMY
  bit 0,c
  jr z,.here
  ld hl,sTHEENEMY2
  jr .here
.ram:
  call Fetch
  ld l,a
  call Fetch
  ld h,a
  ld a,[hl+]            ; the name of a person without a name is the one letter TRAINER
  cp $5d
  ld a,[hl-]
  jr nz,.here
  cp $50
  jr nz,.here
  ld hl,wTRAINER
  jr .here

First:                  ; a = first letter of the string command that follows at de
  push hl
  push bc
  push de
  ldh a,[hTB]
  push af
.l:
  call Fetch
  cp $23
  jr nc,.got
  or a
  jr nz,.r
  call Fetch
  ld h,a
  ld a,$ff
.r:
  call Resolve
  call Source
  jr .l
.got:
  ld e,a
  ld d,>EXPHI
  ld a,[de]
  or a
  ld a,e
  jr z,.one
  ld a,[de]
  push af
  dec d
  ld a,[de]
  ld e,a
  pop af
  ld d,a
  ld a,[de]
.one:
  ld l,a
  pop af
  ldh [hTB],a
  ld a,l
  pop de
  pop bc
  pop hl
  ret

; ---- commands ----
Control:
  cp 4
  jr z,PrintStr
  cp 8
  jr c,.cmd
  cp $e
  jr z,.cmd
  cp $f
  jr nz,PrintStr
.cmd:
  or a
  jp z,Extended
  cp $e
  jr z,Article
  cp $f
  jp z,HardSpace
  call Flush
  cp 1
  jp z,NewLine
  cp 2
  jp z,Para
  cp 3
  jp z,Cont
  cp 5
  jp z,Number
  cp 6
  jp z,Bcd
  jp Native
PrintStr:               ; a string: print it, with the letters that follow it known to Measure
  push hl
  call Resolve
PrintRes:               ; hl, c = string; position on the stack
  ld a,[WFOLLOW]
  push af
  ldh a,[hTB]
  push af
  push hl
  push bc
  call Measure
  pop bc
  pop hl
  ld [WFOLLOW],a
  push de
  ld a,c
  ld d,h
  ld e,l
  ld hl,sp+6
  push af
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  pop af
  ldh [hTB],a
  call ColsLeft
  call Print
  pop de
  pop af
  ldh [hTB],a
  pop af
  ld [WFOLLOW],a
  inc sp
  inc sp
  ret
Article:                ; "a " or "an " before a string that is only known now
  ld bc,sA
Art:
  call First
  push hl
  ld h,b
  ld l,c
  inc hl                ; "an " is kept behind "a "
  inc hl
  inc hl
  cp cA
  jr z,.an
  cp cE
  jr z,.an
  cp cI
  jr z,.an
  cp cO
  jr z,.an
  cp cUU
  jr z,.an
  dec hl
  dec hl
  dec hl
.an:
  ld c,ENGINEBANK
  jp PrintRes
Extended:
  call Fetch
  cp xSTRINGS
  jr nc,.str
  cp 5
  jr z,.kern
  cp 7
  jr z,.join
  cp 2
  jr z,.cap
  call Flush
  or a
  jr z,.half
  cp 1
  jp z,ScrollUp
  cp 3
  jr z,.soft
  cp 4
  jr z,.rows
                        ; go on at a column of the row
  call Fetch
  ld l,a
  ldh a,[hLSL]
  add l
  ld l,a
  ldh a,[hLSH]
  adc 0
  ld h,a
  ld a,8
  ldh [hTL],a
  ret
.join:                  ; behind another string; the space in front is left out when there is none
  ldh a,[hLSL]
  cp l
  ret nz
  call Join
  ret z
  call Fetch
  cp $7f
  ret z
  dec de
  ret
.cap:                   ; article at the start of a sentence
  ld bc,sAC
  jp Art
.rows:
  call Rows4
  jp ColsLeft
.str:
  push hl
  ld h,a
  ld a,$ff
  call Resolve
  jp PrintRes
.soft:                  ; wait for a button within a sentence and go on in the same row
  ld a,l
  cp <ROW3-1
  jr nc,.last
  ld a,[WMODE]          ; not yet in the last row: the wait before the box moves will do
  or a
  ret z
  jp ArrowWait
.last:
  call ArrowWait
  ldh a,[hFL]           ; when the box is full, it moves up without another wait
  or 8
  ldh [hFL],a
  ret
.half:                  ; next row of the screen (menu mode)
  ld bc,20
  jr NextLine
.kern:                  ; one column of pixels back
  ldh a,[hTL]
  dec a
  ldh [hTL],a
  ret
Number:                 ; address, bytes and digits
  push hl
  call .get
  push de
  ld d,b
  ld e,c
  ld b,a
  and $f
  ld c,a
  ld a,b
  swap a
  and $f
  or $40
  bit 3,a               ; 9x: with leading zeros
  jr z,.n
  xor $c8
.n:
  ld b,a
  ld hl,WNUM
  call PRINTNUM
.done:
  ld [hl],$50
  pop de
  ld hl,WNUM
  jp PrintRes
.get:
  call Fetch
  ld c,a
  call Fetch
  ld b,a
  jp Fetch
Bcd:
  push hl
  call Number__get
  push de
  ld d,b
  ld e,c
  ld c,a
  ld hl,WNUM
  call PRINTBCD
  jr Number__done
Native:                 ; length and original commands (sounds, pauses, waiting)
  call Fetch
  push de
  push af
  ld b,h
  ld c,l
  ld h,d
  ld l,e
  call FarCmd
  ld h,b
  ld l,c
  pop af
  pop de
  add e
  ld e,a
  jr nc,.a
  inc d
.a:
  jp ColsLeft

NewLine:
  call Flush
  ldh a,[hFL]
  and 2
  jr z,BoxLine
  ld bc,40
NextLine:
  ldh a,[hLSL]
  add c
  ldh [hLSL],a
  ld l,a
  ldh a,[hLSH]
  adc b
  ldh [hLSH],a
  ld h,a
Fresh:                  ; nothing drawn yet in this row
  ld a,8
  ldh [hTL],a
  jp ColsLeft
BoxLine:
  ld a,[WMODE]
  or a
  ld a,l
  jr z,.wide
  ld l,<ROW1
  cp <ROW1-1
  jr c,Fresh
  ld l,<ROW2
  cp <ROW2-1
  jr c,Fresh
.wide:
  ld l,<ROW3
  cp <ROW3-1
  jr c,Fresh
Cont3:                  ; the box is full
  ldh a,[hFL]
  xor 8
  ldh [hFL],a
  bit 3,a
  call nz,ArrowWait
Scroll2:
  push de
  call SCROLL1
  call SCROLL1
Row2:
  pop de
  ld hl,ROW2
  ld a,[WMODE]
  or a
  jr nz,Fresh
  ld hl,ROW3
  jr Fresh
Cont:                   ; wait for a button, then go on below what is there
  call ArrowWait
ScrollUp:
  ld a,l
  cp <ROW3-1
  jr nc,Scroll2
  cp <ROW2-1
  jr c,NewLine
  push de
  call SCROLL1
  jr Row2
Para:                   ; new page
  call ArrowWait
  push de
  ld hl,ROW0
  ld bc,$0412
  call CLEARAREA
  ld c,20
  call DELAYFRAMES
  pop de
  xor a
  ld [WMODE],a
  ldh a,[hFL]
  and $f7
  ldh [hFL],a
  ld hl,ROW1
  jr Fresh

; ---- drawing ----
Glyph:                  ; a = letter -> hl = its eight rows, a = the first (width in the lowest bits)
  sub $7f
  ld l,a
  ld h,0
  add hl,hl
  add hl,hl
  add hl,hl
  push de
  ld de,FONT
  add hl,de
  pop de
  ld a,[hl]
  ret
PutLetter:
  push de
  ld e,a
  push hl
  call Glyph
  and 7
  cp 1
  jr z,.sign
  ld a,e
  ld d,h
  ld e,l
  pop hl
  ldh a,[hTL]
  cp 8
  jr c,.open
  sub 8
  ldh [hTL],a
  call NewTile
.open:
  push bc
  push hl
  ld a,[de]
  and 7
  ld c,a                ; width with the space behind it
  ldh a,[hTL]
  ld b,a                ; to the right
  add c
  ldh [hTL],a
  push bc
  push de
  ld a,b
  call Shift
  ld a,1
  ld [WDIRTY],a
  pop de
  pop bc
  pop hl
  ldh a,[hTL]
  cp 10
  jr c,.done
  sub 8
  ldh [hTL],a
  ld a,8                ; the rest of it in the next tile
  sub b
  pop bc
  call NewTile
  push bc
  push hl
  add 7
  call Shift
  ld a,1
  ld [WDIRTY],a
  pop hl
.done:
  pop bc
  pop de
  jp Tick
PutLetter__sign:        ; not one of ours: a column of its own
  pop hl
  call Flush
  ld a,8
  ldh [hTL],a
  ld a,e
  ld [hl+],a
  dec b
  pop de
  jp Tick
Shift:                  ; the eight rows of a letter (de) into the buffer: a = 0-7 to the right, a = 8-14 1-7 to the left
  add a
  add <.tab
  ld l,a
  ld a,>.tab
  adc 0
  ld h,a
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  push hl
  ld hl,WBUF
  ld c,8
  ret
.tab:
  dw .r0,.r1,.r2,.r3,.r4,.r5,.r6,.r7,.l1,.l2,.l3,.l4,.l5,.l6,.l7
.r0:
  ld a,[de]
  inc de
  and $f8
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r0
  ret
.r1:
  ld a,[de]
  inc de
  and $f8
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r1
  ret
.r2:
  ld a,[de]
  inc de
  and $f8
  srl a
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r2
  ret
.r3:
  ld a,[de]
  inc de
  and $f8
  srl a
  srl a
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r3
  ret
.r4:
  ld a,[de]
  inc de
  and $f8
  srl a
  srl a
  srl a
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r4
  ret
.r5:
  ld a,[de]
  inc de
  and $f8
  srl a
  srl a
  srl a
  srl a
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r5
  ret
.r6:
  ld a,[de]
  inc de
  and $f8
  srl a
  srl a
  srl a
  srl a
  srl a
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r6
  ret
.r7:
  ld a,[de]
  inc de
  and $f8
  srl a
  srl a
  srl a
  srl a
  srl a
  srl a
  srl a
  or [hl]
  ld [hl+],a
  dec c
  jr nz,.r7
  ret
.l1:
  ld a,[de]
  inc de
  and $f8
  add a
  ld [hl+],a
  dec c
  jr nz,.l1
  ret
.l2:
  ld a,[de]
  inc de
  and $f8
  add a
  add a
  ld [hl+],a
  dec c
  jr nz,.l2
  ret
.l3:
  ld a,[de]
  inc de
  and $f8
  add a
  add a
  add a
  ld [hl+],a
  dec c
  jr nz,.l3
  ret
.l4:
  ld a,[de]
  inc de
  and $f8
  add a
  add a
  add a
  add a
  ld [hl+],a
  dec c
  jr nz,.l4
  ret
.l5:
  ld a,[de]
  inc de
  and $f8
  add a
  add a
  add a
  add a
  add a
  ld [hl+],a
  dec c
  jr nz,.l5
  ret
.l6:
  ld a,[de]
  inc de
  and $f8
  add a
  add a
  add a
  add a
  add a
  add a
  ld [hl+],a
  dec c
  jr nz,.l6
  ret
.l7:
  ld a,[de]
  inc de
  and $f8
  add a
  add a
  add a
  add a
  add a
  add a
  add a
  ld [hl+],a
  dec c
  jr nz,.l7
  ret
Half:                   ; four rows from hl to the address on the stack: four registers, written within 20 cycles, because
  ld b,[hl]             ; the pause between two lines is short when there are many sprites in them; hl = behind them
  inc l
  ld c,[hl]
  inc l
  ld d,[hl]
  inc l
  ld e,[hl]
  ld a,[WPLANES+1]
  or a
  jr z,.n
  ld a,b
  cpl
  ld b,a
  ld a,c
  cpl
  ld c,a
  ld a,d
  cpl
  ld d,a
  ld a,e
  cpl
  ld e,a
.n:
  ld hl,sp+2
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  ldh a,[$ff]           ; no interrupt in between
  push af
  xor a
  ldh [$ff],a
.w:
  ldh a,[$41]
  and 2
  jr nz,.w
  ld a,b
  ld [hl+],a
  ld [hl+],a
  ld a,c
  ld [hl+],a
  ld [hl+],a
  ld a,d
  ld [hl+],a
  ld [hl+],a
  ld a,e
  ld [hl+],a
  ld [hl+],a
  ldh a,[$41]           ; (the line may have begun, or an interrupt may have come in between)
  and 3
  cp 3
  jr nz,.ok
  ld a,l
  sub 8
  ld l,a
  jr nc,.w
  dec h
  jr .w
.ok:
  pop af
  ldh [$ff],a
  ret
Flush:                  ; the last tile into video RAM (the screen may be on); keeps all registers
  push af
  ld a,[WDIRTY]
  or a
  jp z,.no
  push bc
  push de
  push hl
  xor a
  ld [WDIRTY],a
  ld a,[WCUR]
  swap a
  ld l,a
  and $f
  cp 8                  ; tiles 00-5f stand behind the others
  jr nc,.a
  or $10
.a:
  or $80
  ld h,a
  ld a,l
  and $f0
  ld l,a
  ld de,WPLANES         ; both planes alike: ff 0 ff 0 or ff ff ff ff
  ld a,[de]
  inc e
  inc a
  jr nz,.mixed
  ld a,[de]
  inc e
  ld c,a                ; colour behind the letters
  ld a,[de]
  inc e
  inc a
  jr nz,.mixed
  ld a,[de]
  cp c
  jr nz,.mixed
  push hl
  ld hl,WBUF
  call Half
  pop de
  push hl
  ld hl,WBUF+4
  call Half
  pop de
  jp .end
.mixed:
  push hl
  ld hl,WBUF+7          ; the rows of both planes, last one first
.r:
  ld de,WPLANES
  ld a,[de]
  inc e
  and [hl]
  ld b,a
  ld a,[de]
  inc e
  xor b
  ld c,a
  ld a,[de]
  inc e
  and [hl]
  ld b,a
  ld a,[de]
  xor b
  ld b,a
  ld d,h
  ld a,l
  pop hl                ; (the address stays on top)
  push bc
  push hl
  ld h,d
  ld l,a
  dec l
  cp <WBUF
  jr nz,.r
  pop hl
  ld e,4
.two:
  pop bc
  ld d,b
  ld a,c
  pop bc
  push bc
  push de
  ld e,a
  ldh a,[$ff]           ; no interrupt in between
  push af
  xor a
  ldh [$ff],a
.w:
  ldh a,[$41]
  and 2
  jr nz,.w
  ld a,e
  ld [hl+],a
  ld a,d
  ld [hl+],a
  ld a,c
  ld [hl+],a
  ld a,b
  ld [hl-],a
  ldh a,[$41]           ; (the line may have begun, or an interrupt may have come in between)
  and 3
  cp 3
  jr nz,.ok
  dec l
  dec l
  jr .w
.ok:
  pop af
  ldh [$ff],a
  inc l
  inc l
  pop de
  pop bc
  dec e
  jr nz,.two
.end:
  pop hl
  pop de
  pop bc
.no:
  pop af
  ret
Planes:                 ; colours of the letters: the long dash (e3) of the font that is loaded shows them
  push de
  push bc
  push hl
  call .do
  pop hl
  pop bc
  pop de
  ret
.do:
  ld hl,$8e38
  ldh a,[$ff]           ; no interrupt in between
  push af
  xor a
  ldh [$ff],a
.w:
  ldh a,[$41]
  and 2
  jr nz,.w
  ld c,[hl]
  inc l
  ld b,[hl]
  dec l
  ldh a,[$41]           ; (an interrupt may have come in between)
  and 2
  jr nz,.w
  pop af
  ldh [$ff],a
  ld a,c
  ld hl,WPLANES
  call .one
  ld a,b
.one:
  ld de,$ff00
  cp $81                ; light on dark
  jr z,.dark
  inc a
  jr nz,.put
  ld d,a                ; this plane is full everywhere
.dark:
  dec e
.put:
  ld a,d
  ld [hl+],a
  ld a,e
  ld [hl+],a
  ret
NewTile:                ; a free tile at hl, inc hl; keeps a
  call Flush
  push af
  dec b
  push de
  push bc
  push hl
  ld hl,WBUF
  ld b,8
  xor a
.c:
  ld [hl+],a
  dec b
  jr nz,.c
  call Pools
  jr nc,.got
  call Extra
  jr nc,.set
  ldh a,[hFL]
  bit 4,a
  jr nz,.again          ; the second time in one text
  or $10
  ldh [hFL],a
  call Sweep            ; none: see which ones are still in use
  call SweepWindows
  call SweepShown
  call Pools
  jr nc,.got
.again:
  call Sweep            ; the picture that is about to be replaced has to go
  call SweepWindows
  call .hide
  jr nc,.got
  call Sweep            ; the windows that wait behind others have to go
  call SweepTop
  call .hide
  jr nc,.got
  call Sweep
  call SweepPart
  call .hide
  jr nc,.got
  call Sweep
  call .hide
.got:
  call Mark
.set:
  ld [WCUR],a
  pop hl
  ld [hl+],a
  pop bc
  pop de
  pop af
  ret
.hide:
  call HideOld
Pools:                  ; a free tile: 80-e2, or c1-e2 with a keyboard on the screen; carry: there is none (a = any)
  ld hl,WRING
  ld de,$6300           ; number of tiles, first one
  ld a,[WNATIVE]
  or a
  jr z,.b
  ld de,$2241
.b:
  ld b,d
.t:
  ld a,[hl]
  inc a
  cp d
  jr c,.k
  xor a
.k:
  ld [hl],a
  add e
  push hl
  call Bit
  and [hl]
  pop hl
  ld a,[hl]
  jr z,.free
  dec b
  jr nz,.t
  add e
  or $80
  scf
  ret
.free:
  add e
  or $80
  ret
Bit:                    ; a = tile (without bit 7) -> hl = byte in WUSED, a = bit
  push bc
  ld b,a
  rrca
  rrca
  rrca
  and $f
  add <WUSED
  ld l,a
  ld h,>WUSED
  ld a,b
  and 7
  ld b,a
  add a
  add a
  add b                 ; 5 bytes each
  add <.one
  ld c,a
  ld a,>.one
  adc 0
  ld b,a
  push bc
  ret
.one:
  ld a,1
  pop bc
  ret
  nop
  ld a,2
  pop bc
  ret
  nop
  ld a,4
  pop bc
  ret
  nop
  ld a,8
  pop bc
  ret
  nop
  ld a,$10
  pop bc
  ret
  nop
  ld a,$20
  pop bc
  ret
  nop
  ld a,$40
  pop bc
  ret
  nop
  ld a,$80
  pop bc
  ret
Mark:                   ; a = tile in use; keeps a
  push hl
  push af
  and $7f
  call Bit
  or [hl]
  ld [hl],a
  pop af
  pop hl
  ret
Sweep:                  ; all tiles free but those on the screen
  ld hl,WEXTRA
  ld [hl],$60
  ld hl,WUSED
  ld b,13
  xor a
.c:
  ld [hl+],a
  dec b
  jr nz,.c
  jp SweepScreen
SweepList:              ; list of places: address, length; 0 = end
  ld a,[hl+]
  ld e,a
  ld a,[hl+]
  ld d,a
  or e
  ret z
  ld a,[hl+]
  ld c,a
  ld a,[hl+]
  ld b,a
  push hl
  call .one
  pop hl
  jr SweepList
.one:                   ; bc places from de
  inc b
  inc c
  jr .d
.o:
  ld a,[de]
  inc de
  cp $80
  jr nc,.m
.d:
  dec c
  jr nz,.o
  dec b
  jr nz,.o
  ret
.m:
  cp $e3
  call c,Mark
  jr .d
SweepShown:             ; the tiles that are on the television now, which may be the ones before the next change
  ld h,0
  jr HideOld__go
HideOld:                ; what is on the television with letters that are not in use any more: blank
  ld h,1
.go:
  ldh a,[hMAPLO]
  or a
  ret nz
  ld e,a
  ldh a,[hMAPHI]
  ld d,a
  and $fb
  cp $98
  ret nz
  ld b,18
.r:
  ldh a,[$ff]
  push af
  and $fd
  ldh [$ff],a
  ld c,20
.w:
  ldh a,[$41]
  and 2
  jr nz,.w
  ld a,[de]
  cp $80
  jr c,.n
  cp $e3
  jr nc,.n
  bit 0,h
  jr nz,.h
  call Mark
.n:
  inc de
  dec c
  jr nz,.w
  pop af
  ldh [$ff],a
  ld a,e
  add 12
  ld e,a
  jr nc,.s
  inc d
.s:
  dec b
  jr nz,.r
  ret
.h:
  push hl
  and $7f
  call Bit
  and [hl]
  pop hl
  jr nz,.n
.v:
  ldh a,[$41]
  and 2
  jr nz,.v
  ld a,$7f
  ld [de],a
  jr .n
SweepScreen:
  ld de,ROW0-261
  ld bc,360
  call SweepList__one
  ld hl,WUSED           ; no letters of the font any more: the keyboard has gone
  ld b,8
  xor a
.k:
  or [hl]
  inc hl
  dec b
  jr nz,.k
  or a
  ret nz
  ld a,[WNATIVE]
  or a
  ret z
  dec a
  ld [WNATIVE],a
  ret

; ---- numbers that the game prints itself ----
Redraw:                 ; hl = behind the number, WNPOS = its first column: draw it in our letters
  ld a,[WNPOS]
  ld e,a
  ld a,[WNPOS+1]
  ld d,a
  sub SCRHI
  cp 2
  ret nc
  ld a,l
  sub e
  ret z
  cp 11
  ret nc
  ld b,a                ; columns
  dec de                ; right behind a sign (/ x No. :L) the number stands at the left
  ld a,[de]
  inc de
  cp $60
  jr c,.skip
  cp $79
  jr c,.sign
  cp $e8
  jr c,.skip
.sign:
  ld a,$40
  ld [WNFLAG],a
.skip:                  ; columns in front that the game left as they were
  ld a,[de]
  cp $7f
  jr z,.go
  cp $f6
  jr nc,.go
  inc de
  dec b
  jr nz,.skip
  ret
.go:
  call Planes
  ldh a,[hFL]
  push af
  ldh a,[hTL]
  push af
  push de
  push bc
  ld hl,WNUM
  ld c,0                ; its width
.c:
  ld a,[de]
  inc de
  cp $7f
  jr z,.next
  jr c,.no
  ld [hl+],a
  push hl
  call Glyph
  pop hl
  and 7
  cp 1
  jr z,.no
  add c
  ld c,a
.next:
  dec b
  jr nz,.c
  ld [hl],b
  ld a,c
  pop bc
  pop hl
  or a
  jr z,.out             ; nothing but blanks
  ld c,a
  ld a,[WNFLAG]
  and $c0
  ld a,0
  jr nz,.left
  ld a,b
  add a
  add a
  add a
  sub c
.left:
  ld d,a
  ld c,b
.blank:                 ; columns in front of it
  ld a,d
  cp 8
  jr c,.draw
  sub 8
  ld d,a
  ld a,$7f
  ld [hl+],a
  dec c
  jr .blank
.draw:
  add 8
  ldh [hTL],a
  ld a,2
  ldh [hFL],a
  ld b,c
  ld de,WNUM
.l:
  ld a,[de]
  inc de
  or a
  jr z,.rest
  call PutLetter
  jr .l
.rest:
  call Done
  ld a,b
  or a
  jr z,.out
.r:
  ld a,$7f
  ld [hl+],a
  dec b
  jr nz,.r
.out:
  pop af
  ldh [hTL],a
  pop af
  ldh [hFL],a
  ret
.no:                    ; signs that are not ours
  pop bc
  pop de
  jr .out
