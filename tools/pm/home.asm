; small routines in bank 0
Hook:                   ; PlaceString found a code it does not know, or a letter, at de
  ldh a,[hBANK]
  push af
  ldh [hTB],a
  ld a,ENGINEBANK
  call SetBank
  call $4000
  pop af
  call SetBank
  dec de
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
