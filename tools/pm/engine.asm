; English text engine (SM83).  Lives in its own ROM bank; text is read from other banks
; through the home routine Fetch.  Assembled by tools/pm/asm.py with the addresses of each game.
;
; HRAM: hTB bank the text is read from, hFL bit 0 letter parity / bit 1 menu mode, hTL letters that
;       follow the string being printed, hLSL/hLSH start of the line (menu mode)
; hl = position on the screen, b = columns left in the row, de = text

Entry:                  ; from Hook: d = code, bc = the two bytes after it, hl = position
  ld a,d
  cp cT
  jr z,BoxText
  cp cU
  jr z,MenuText
  cp cV
  jr nz,Single
  ld b,>SHORTBASE       ; one byte index
  ld a,c
  add <SHORTBASE
  ld c,a
  jr nc,.v
  inc b
.v:
  call MenuText
  ld e,1
  ret
Single:                 ; a name code, or an old one byte word: print it without wrapping
  push de
  ld a,l
  ldh [hLSL],a
  ld a,h
  ldh [hLSH],a
  ld a,2
  ldh [hFL],a
  xor a
  ldh [hTL],a
  ld a,d
  ld d,b
  ld e,c                ; ResolveD takes the parameters from de here
  ld b,99
  call NameOf
  jr c,.none
  call PrintSub
.none:
  pop de
  ld a,d
  ld e,1
  cp $20
  ret c                 ; name codes have a parameter
  ld e,0
  ret
MenuText:
  ld a,l
  ldh [hLSL],a
  ld a,h
  ldh [hLSH],a
  ld a,2
  jr Start
BoxText:
  xor a
Start:
  ldh [hFL],a
  push hl
  call LookUp           ; de, hTB
  pop hl
  xor a
  ldh [hTL],a
  ldh a,[hFL]
  ld b,99
  and 2
  call z,FirstRow
  call Print
  ld e,2
  ret
LookUp:                 ; bc = index -> de, hTB
  ld h,b
  ld l,c
  add hl,hl
  add hl,bc
  ld bc,INDEX
  add hl,bc
  ld a,INDEXBANK
  ldh [hTB],a
  ld d,h
  ld e,l
  call Fetch
  ld l,a
  call Fetch
  ld h,a
  call Fetch
  ldh [hTB],a
  ld d,h
  ld e,l
  ret
FirstRow:               ; where the text starts, and how many columns are left there
  ld a,l
  cp ROW1
  jr nz,.a
  ld l,ROW0
.a:
  cp ROW3
  jr nz,ColsLeft
  ld l,ROW2
ColsLeft:
  ld a,l
  ld b,ROW0+18
  cp ROW1-2
  jr c,.b
  ld b,ROW1+18
  cp ROW2-2
  jr c,.b
  ld b,ROW2+18
  cp ROW3-2
  jr c,.b
  ld b,ROW3+17          ; the last column of the last row belongs to the arrow
.b:
  ld a,b
  sub l
  ld b,a
  ret

Print:                  ; print the string at de until its end
  call Fetch
  cp $50
  ret z
  cp $23
  jr c,.ctl
  call PutCode
  jr Print
.ctl:
  call Control
  jr Print

PutCode:                ; one letter or one group of letters
  ld c,a
  push hl
  ld h,>EXPHI
  ld l,c
  ld a,[hl]
  or a
  jr z,.one
  dec h                 ; EXPLO
  ld l,[hl]
  ld h,a
.loop:
  ld a,[hl+]
  cp $50
  jr z,.end
  cp $7f
  jr z,.sp
  ld c,a
  ld a,[hl+]
  push af
  dec hl
  pop af
  push hl
  ld a,l
  ld [$ff00+hXL],a
  pop hl
  jr .end
.sp:
.end:
  pop hl
  ret
.one:
  pop hl
  ret
