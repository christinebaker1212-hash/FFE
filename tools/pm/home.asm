; small routines in bank 0
Hook:                   ; PlaceString found a code it does not know: a = code, de = its address
  push de
  push af
  inc de
  ld a,[de]
  ld c,a
  inc de
  ld a,[de]
  ld b,a
  pop de
  ldh a,[hBANK]
  push af
  ld a,ENGINEBANK
  call SetBank
  call $4000
  pop af
  call SetBank
  ld a,e
  pop de
  add e
  ld e,a
  jr nc,.a
  inc d
.a:
  jp PSNEXT             ; inc de, next character
Fetch:                  ; a = byte at de in the text bank, inc de
  ldh a,[hTB]
  call SetBank
  ld a,[de]
  inc de
  push af
  ld a,ENGINEBANK
  call SetBank
  pop af
  ret
FarCmd:                 ; the original text commands at hl in the text bank
  ldh a,[hTB]
  call SetBank
  call TEXTCMD
  ld a,ENGINEBANK
SetBank:
  ldh [hBANK],a
  ld [$2000],a
  ret
