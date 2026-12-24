; English text engine (SM83).  Lives in its own ROM bank; text is read from any bank through
; the home routine Fetch.  Assembled by tools/pm/asm.py with the addresses of each game.
;
; hl = position on the screen, b = columns left in the row, de = text, hTB = bank of the text
; hFL  bit 0: letter parity (the pause comes after every second letter), bit 1: menu mode,
;      bit 3: the text before has been read, the box may move up
; hTL  letters that follow the inserted string being printed, up to the next space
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
  call Measure
  dec a                 ; 0: nothing follows
  cp b
  ret c
  inc a
  ret z
  jp NewLine
Space:
  ldh a,[hFL]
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
  ld [hl+],a
  dec b
  ldh a,[hFL]
  xor 1
  ldh [hFL],a
  rrca
  ret c
  jp LETTERDELAY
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
  scf
  ret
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
  jr MeasureRaw
.bcd:
  inc de
  inc de
  call Fetch
  and $f
  add a
  add b
  ld b,a
  jr MeasureRaw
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
  jr MeasureRaw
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
  jr .ptr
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
  jp z,PutSpace
PrintStr:               ; a string: print it, with the letters that follow it known to Measure
  push hl
  call Resolve
PrintRes:               ; hl, c = string; position on the stack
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
  jr PrintRes
Extended:
  call Fetch
  cp xSTRINGS
  jr nc,.str
  or a
  jr z,.half
  cp 1
  jr z,.scroll
  cp 2
  jr nz,.soft
  ld bc,sAC             ; article at the start of a sentence
  jr Art
.str:
  push hl
  ld h,a
  ld a,$ff
  call Resolve
  jr PrintRes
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
