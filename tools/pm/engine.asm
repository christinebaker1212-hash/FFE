; English text engine (SM83).  Lives in its own ROM bank; text is read from any bank through
; the home routine Fetch.  Assembled by tools/pm/asm.py with the addresses of each game.
;
; hl = position on the screen, b = columns left in the row, de = text, hTB = bank of the text
; hFL  bit 0: letter parity (the pause comes after every second letter), bit 1: menu mode,
;      bit 3: the text before has been read, the box may move up,
;      bit 4: condensed letters (the row is wider than its window), bit 5: the narrower ones of them
; hTL  letters that follow the inserted string being printed, up to the next space;
;      with condensed letters: columns of pixels used in the last tile
; hLSL/hLSH  start of the line (menu mode)
;
; codes in a text: 00 xx extended command, 01-0F commands, 10-1F xx names, 20/21 xx xx text
; number, 22 xx short text number, 25 xx the same for the text box, 23-FF letters and groups of letters, 50 end

Entry:                  ; from Hook: d = code, bc = the two bytes after it, hl = position
  ld a,d
  cp cT
  jp z,BoxText
  cp cU
  jp z,MenuText
  cp cV
  jr z,.short
  cp cW
  jr z,.short
  cp cSNL
  jr nz,Single
  call ToEdge           ; next row of the screen, column 2
  ld a,b
  add 3
  ld c,a
  ld b,0
  add hl,bc
  ld e,b
  ret
.short:
  ld a,c                ; one byte index
  add <SHORTBASE
  ld c,a
  ld a,>SHORTBASE
  adc 0
  ld b,a
  ld a,d
  cp cW
  jr z,.box
  call MenuText
  jr .s1
.box:
  call BoxText
.s1:
  ld e,1
  ret
Single:                 ; a name code, or an old one byte word
  push de
  ld a,6
  ldh [hFL],a
  call SetLine
  push hl
  ld a,d
  ld d,b
  ld e,c
  call Resolve1         ; the parameter is in c
  jr c,.none
  ld d,h
  ld e,l
  ld a,c
  ldh [hTB],a
  pop hl
  call ToEdge
  call Print
  jr .end
.none:
  pop hl
.end:
  pop de
  ld a,d
  ld e,0
  cp $10
  ret c
  cp $20
  ret nc
  inc e                 ; name codes have a parameter
  ret
ToEdge:                 ; b = columns from hl to column 18 of the screen
  push hl
  ld a,h
  sub SCRHI
  ld h,a
  cp 2
  ld b,99
  jr nc,.e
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
.e:
  pop hl
  ret
SetLine:
  xor a
  ldh [hTL],a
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
  call Print
  ld e,2
  ret
BoxText:
  xor a
  ldh [hFL],a
  call SetLine
  push hl
  call LookUp
  call Source
  pop hl
  call FirstRow
  ld a,b
  cp 17
  jr nc,.go
  or a                  ; goes on behind another text: the first word may need a new line
  jr z,.nl
  dec hl
  ld a,[hl+]
  cp $7f
  jr nz,.go
  call Measure
  or a
  jr z,.go
  dec a
  cp b
  jr c,.go
.nl:
  call NewLine
.go:
  call Print
  ld e,2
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
FirstRow:               ; where the text starts, and how many columns are left there
  ld a,l
  cp <ROW1
  jr nz,.a
  ld l,<ROW0
.a:
  cp <ROW3
  jr nz,ColsLeft
  ld l,<ROW2
ColsLeft:
  ldh a,[hFL]
  and 2
  ld b,99
  ret nz
  ld a,l
  ld b,<ROW0+18
  cp <ROW1-1
  jr c,.b
  ld b,<ROW1+18
  cp <ROW2-1
  jr c,.b
  ld b,<ROW2+18
  cp <ROW3-1
  jr c,.b
  ld b,<ROW3+17         ; the last column of the last row belongs to the arrow
.b:
  ld a,b
  sub l
  ld b,a
  ret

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
  jr nz,PutLetter
  call PutLetter
  ldh a,[hFL]
  bit 4,a
  ret nz
  call Measure
  dec a                 ; 0: nothing follows
  cp b
  ret c
  inc a
  ret z
  jp NewLine
Space:
  ldh a,[hFL]
  bit 4,a
  jr nz,PutSpace
  and 6
  cp 2
  jr z,PutSpace
  call Measure
  or a
  jr z,PutSpace0        ; a command follows
  cp b
  jp nc,NewLine
PutSpace:
  ld a,$7f
PutLetter:
  push af
  ldh a,[hFL]
  bit 4,a
  jp nz,Condensed
  pop af
  ld [hl+],a
  dec b
  ldh a,[hFL]
  xor 1
  ldh [hFL],a
  rrca
  ret c
  jp LETTERDELAY
HardSpace:              ; with condensed letters: a whole column
  ldh a,[hFL]
  bit 4,a
  jr z,PutSpace
  ld a,8
  ldh [hTL],a
  ld a,$7f
  ld [hl+],a
  ret
PutSpace0:
  ld a,b
  or a
  ret z
  jr PutSpace

Measure:                ; a = letters from de up to the next space, command or end of the text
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
  ldh a,[hTL]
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
  scf                   ; new line, page
  ret
.ext:
  call Fetch
  cp xSTRINGS
  jr nc,.sub
  cp 5
  jp z,MeasureRaw
  cp 6
  jr z,.one
  cp 4
  scf
  ret nz
  inc de                ; the width of a name
.one:
  inc de
  jp MeasureRaw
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
  inc b                 ; a / an
  inc b
.end:
  scf
  ret
.num:
  inc de
  inc de
  call Fetch
  and $f
  add b
  ld b,a
  jp MeasureRaw
.bcd:
  inc de
  inc de
  call Fetch
  and $f
  add a
  add b
  ld b,a
  jp MeasureRaw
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
  cp 4
  jr nz,.x
  inc de
  inc de
  jr .l
.x:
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
  or a
  jp z,Extended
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
  cp 7
  jp z,Native
  cp $e
  jp z,Article
  cp $f
  jp z,HardSpace
PrintStr:               ; a string: print it, with the letters that follow it known to Measure
  push hl
  call Resolve
PrintRes:               ; hl, c = string; position on the stack
  ldh a,[hFL]
  bit 4,a
  jr nz,.thin
  ldh a,[hTL]
  push af
  ldh a,[hTB]
  push af
  push hl
  push bc
  call Measure
  pop bc
  pop hl
  ldh [hTL],a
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
  call RestoreB
  call Print
  pop de
  pop af
  ldh [hTB],a
  pop af
  ldh [hTL],a
  inc sp
  inc sp
  ret
.thin:                  ; condensed letters: nothing to measure
  push de
  ld d,h
  ld e,l
  ld hl,sp+2
  ld a,[hl+]
  ld h,[hl]
  ld l,a
  ldh a,[hTB]
  ld b,a
  push bc
  ld a,c
  ldh [hTB],a
  call Print
  pop bc
  ld a,b
  ldh [hTB],a
  pop de
  inc sp
  inc sp
  ret
RestoreB = ColsLeft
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
  or a
  jr z,.half
  cp 1
  jr z,.scroll
  cp 4
  jp z,Fit
  cp 5
  jr z,.kern
  cp 6
  jr z,.column
  cp 2
  jr nz,.soft
  ld bc,sAC             ; article at the start of a sentence
  jp Art
.str:
  push hl
  ld h,a
  ld a,$ff
  call Resolve
  jp PrintRes
.soft:                  ; wait for a button within a sentence and go on in the same row
  call ArrowWait
  ld a,l
  cp <ROW2-1
  ret c
  ldh a,[hFL]           ; when that row is full, the box moves up without another wait
  or 8
  ldh [hFL],a
  ret
.half:                  ; next row of the screen (menu mode)
  ld bc,20
  jp NextLine
.column:                ; go on at a column of the row
  call Fetch
  ld l,a
  ldh a,[hLSL]
  add l
  ld l,a
  ldh a,[hLSH]
  adc 0
  ld h,a
  ldh a,[hFL]
  bit 4,a
  ret z
  ld a,8
  ldh [hTL],a
  ret
.kern:                  ; one column of pixels back
  ldh a,[hFL]
  bit 4,a
  ret z
  ldh a,[hTL]
  dec a
  ldh [hTL],a
  ret
.scroll:                ; scroll without waiting
  jp ScrollUp
Number:                 ; address, bytes and digits
  call Fetch
  ld c,a
  call Fetch
  ld b,a
  call Fetch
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
  call PRINTNUM
  pop de
  jp ColsLeft
Bcd:
  call Fetch
  ld c,a
  call Fetch
  ld b,a
  call Fetch
  push de
  ld d,b
  ld e,c
  ld c,a
  call PRINTBCD
  pop de
  jp ColsLeft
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
  ldh a,[hFL]
  and 6
  ld bc,40
  jr z,BoxLine
  cp 6
  jr nz,NextLine
  ld c,20
NextLine:
  ldh a,[hLSL]
  add c
  ldh [hLSL],a
  ld l,a
  ldh a,[hLSH]
  adc b
  ldh [hLSH],a
  ld h,a
  ldh a,[hFL]
  bit 4,a
  jr z,.n
  ld a,8
  ldh [hTL],a
.n:
  ld b,99
  ret
BoxLine:
  ld a,l
  ld l,<ROW1
  cp <ROW1-1
  jr c,.ok
  ld l,<ROW2
  cp <ROW2-1
  jr c,.ok
  ld l,<ROW3
  cp <ROW3-1
  jr nc,Cont3           ; the box is full
.ok:
  jp ColsLeft
Cont3:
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
  ld b,18
  ret
Cont:                   ; wait for a button, then go on below what is there
  call ArrowWait
ScrollUp:
  ld a,l
  cp <ROW3-1
  jr nc,Scroll2
  cp <ROW2-1
  jp c,NewLine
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
  ld hl,ROW0
  ld b,18
  ret

; ---- condensed letters ----
; The tiles of the unused letters POOL.. are drawn when they are needed; one that stands nowhere on
; the screen is free.  The tile behind the last one holds the number of the one used last.
Fit:                    ; letters and columns of pixels (condensed) of the widest row
  call Fetch
  push bc               ; for the way out
  ld b,a
  call Fetch
  ld c,a
  ldh a,[hFL]
  bit 4,a
  jr nz,.out
  and 2
  jr z,.out
  push hl
  push bc
  call ToEdge
  ld a,b
  cp 99
  jr z,.fits
  inc b                 ; columns up to the edge
  ld c,0
.c:
  ld a,[hl+]
  sub $79
  cp 6
  jr c,.border
  inc c
  dec b
  jr nz,.c
  ldh a,[hFL]           ; a name goes on in the next row at the edge
  bit 2,a
  jr nz,.fits
.border:
  ld a,c
  pop bc
  pop hl
  or a
  jr z,.out
  bit 7,b               ; names of a list: all alike in a small window
  jr z,.cmp
  cp 10
  jr c,.thin
  res 7,b
.cmp:
  cp b
  jr nc,.out
.thin:
  push hl
  ld b,a
  add a
  add a
  add a                 ; columns of pixels in the window
  push af
.b:                     ; old condensed letters here are no longer needed
  ld a,[hl]
  sub POOL
  cp POOLN
  jr nc,.b1
  ld [hl],$7f
.b1:
  inc hl
  dec b
  ld a,b
  or a
  jr nz,.b
  pop af
  pop hl
  cp c
  ld b,$10
  jr nc,.m
  ld b,$30
.m:
  ldh a,[hFL]
  or b
  ldh [hFL],a
  ld a,8
  ldh [hTL],a
  jr .out
.fits:
  pop bc
  pop hl
.out:
  pop bc
  ldh a,[hFL]
  bit 4,a
  ret z
  ld b,99
  ret
Condensed:              ; the letter is on the stack
  pop af
  push de
  push bc
  ld e,a
  ldh a,[hTL]
  cp 8
  jr c,.open
  sub 8
  ldh [hTL],a
  call NewTile
.open:
  push hl
  ld a,e
  sub $7f
  ld l,a
  ld h,0
  add hl,hl
  add hl,hl
  add hl,hl
  ldh a,[hFL]
  bit 5,a
  jr z,.m
  ld bc,1032
  add hl,bc
.m:
  push hl
  ld bc,FONTS
  call LookUp
  pop de
  add hl,de
  ld d,h
  ld e,l
  pop hl
  ldh a,[hTB]
  push af
  ld a,c
  ldh [hTB],a
  push de
  call Fetch
  pop de
  and 7
  ld c,a                ; width
  ldh a,[hTL]
  ld b,a                ; to the right
  add c
  ldh [hTL],a
  push de
  push bc
  call Draw
  pop bc
  pop de
  ldh a,[hTL]
  cp 10
  jr c,.done
  sub 8
  ldh [hTL],a
  ld a,8                ; the rest of it in the next tile
  sub b
  or $80
  ld b,a
  call NewTile
  call Draw
.done:
  pop af
  ldh [hTB],a
  pop bc
  pop de
  ret
Draw:                   ; letter at de into the tile in front of hl; b = columns to the right, bit 7: to the left
  push hl
  dec hl
  ld a,[hl]
  call TileAddr
  ld c,8
.row:
  call Fetch
  and $f8
  push bc
  bit 7,b
  jr z,.r
  res 7,b
.l:
  add a
  dec b
  jr nz,.l
  jr .w
.r1:
  srl a
.r:
  dec b
  bit 7,b
  jr z,.r1
.w:
  push de
  ld d,a
  call VRead
  or d
  ld d,a
  call VWrite
  call VWrite
  pop de
  pop bc
  dec c
  jr nz,.row
  pop hl
  ret
TileAddr:               ; a = tile of a letter -> hl
  swap a
  ld l,a
  and $f
  or $80
  ld h,a
  ld a,l
  and $f0
  ld l,a
  ret
VRead:                  ; a = [hl]; the screen may be on
  ldh a,[$41]
  and 2
  jr nz,VRead
  ld e,[hl]
  ldh a,[$41]
  and 2
  jr nz,VRead
  ld a,e
  ret
VWrite:                 ; [hl+] = d
  ldh a,[$41]
  and 2
  jr nz,VWrite
  ld [hl],d
  ldh a,[$41]
  and 2
  jr nz,VWrite
  inc hl
  ret
NewTile:                ; a free tile at hl, inc hl
  push de
  push bc
  push hl
  ld hl,$8000+16*(POOL+POOLN)
  call VRead
  ld c,a
  ld b,POOLN
.try:
  inc c
  ld a,c
  cp POOLN
  jr c,.k
  ld c,0
.k:
  ld a,c
  add POOL
  ld d,a
  ld hl,ROW0-261        ; top left corner of the screen
  ld e,180
.s:
  ld a,[hl+]
  cp d
  jr z,.used
  ld a,[hl+]
  cp d
  jr z,.used
  dec e
  jr nz,.s
  jr .free
.used:
  dec b
  jr nz,.try
.free:
  ld a,d
  push af
  ld d,c
  ld hl,$8000+16*(POOL+POOLN)
  call VWrite
  pop af
  push af
  call TileAddr
  ld de,16
  ld c,e
.z:
  call VWrite
  dec c
  jr nz,.z
  pop af
  pop hl
  ld [hl+],a
  pop bc
  pop de
  ret
