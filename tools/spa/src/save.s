; ---- Sonic Pocket Adventure for Game Boy Color: the saved game (save_data.c), bank SAVEB, by far_call.
; Two copies in cart RAM, A at $A000 and B at $B000, each with a marker and a 16-bit sum. A change goes into A, then
; its sum, then A whole into B: whenever the power goes, one of them is whole. The cart RAM is on only in here, while
; it is read or written. The boot takes A, else B; a cart that never held a save starts one without a word; a save
; damaged in both copies is told about before it is made new (Lot Check).
; What is in it is the original's (ConfigRAM, the high scores): the story's cleared and next level, the emeralds, the
; Game Option's settings, what was seen, the puzzle's parts, the trials' name, best times and high scores.
; (its layout: defs.s SV_*)
section bank SAVEB, $4000
sav_on:     xor a
            ld [MBC5_RAMB], a
            ld a, $0A
            ld [MBC5_RAMG], a
            ret
sav_off:    push af
            xor a
            ld [MBC5_RAMG], a
            pop af
            ret
; the copy at H (page) whole? Z (its marker and its sum); carry: no marker
sv_chk:     push hl
            ld l, 0
            ld de, sv_mark
            ld b, 4
.m:         ld a, [de]
            inc de
            cp [hl]
            inc hl
            jr nz, .n
            dec b
            jr nz, .m
            pop hl
            call sv_sum
            ld a, [hl+]
            cp e
            jr nz, .b
            ld a, [hl]
            cp d
            ret z
.b:         or 1                            ; (NZ, no carry)
            ret
.n:         pop hl
            scf
            sbc a, a                        ; (NZ, carry)
            ret
; the sum of the copy at page H -> DE; HL its place
sv_sum:     ld l, 0
            ld de, $5350                    ; (not zero: an empty RAM does not add up)
            ld b, high(SV_LEN)
.p:         ld a, [hl+]
            add a, e
            ld e, a
            jr nc, .c
            inc d
.c:         xor a
            or l
            jr nz, .p
            dec b
            jr nz, .p
            ret
; A's sum set, then A into B (the RAM on)
sv_commit:  ld h, high(SV_A)
            call sv_sum
            ld a, e
            ld [hl+], a
            ld [hl], d
            ld d, high(SV_B)
            ld h, high(SV_A)
; the copy at page H to page D, its sum too
sv_copy:    ld l, 0
            ld e, l
            ld b, high(SV_LEN)
.p:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, l
            and a
            jr nz, .p
            dec b
            jr nz, .p
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ret
sv_mark:    db "SPA1"

; the boot (main.s start: the display off, the memory cleared): a whole copy found, the other made from it; the
; options, emeralds and puzzle parts into the work RAM
sav_boot:   call sav_on
            ld h, high(SV_A)
            call sv_chk
            jr z, .a
            ld a, 0                         ; (E: bit 0: a marker seen)
            jr c, .nm
            inc a
.nm:        push af
            ld h, high(SV_B)
            call sv_chk
            jr z, .b
            jr c, .nb
            pop af
            jr .dmg
.nb:        pop af
            and a
            jr z, .new
.dmg:       call sav_off
            call sv_error
            call sav_on
.new:       call sv_new
            jr .ld
.b:         pop af
            ld h, high(SV_B)
            ld d, high(SV_A)
            call sv_copy
            jr .ld
.a:         ld h, high(SV_B)                ; (B behind A: the power went between them)
            call sv_chk
            jr nz, .f
            ld hl, SV_A + SV_LEN
            ld a, [SV_B + SV_LEN]
            cp [hl]
            jr nz, .f
            inc hl
            ld a, [SV_B + SV_LEN + 1]
            cp [hl]
            jr z, .ld
.f:         ld h, high(SV_A)
            ld d, high(SV_B)
            call sv_copy
.ld:        ld hl, SV_A + SV_EMR
            ld a, [hl+]
            and $3F
            ld [ss_emr], a
            ld a, [hl+]
            ld [opt_diff], a
            ld a, [hl+]
            ld [opt_lives], a
            ld a, [hl+]
            ld [opt_apo], a
            ld a, [hl+]
            ld [opt_tmo], a
            ld a, 7                         ; (the parts: $FF in the page's rest)
            ldh [rSVBK], a
            ld hl, SV_A + SV_PUZ
            ld de, PUZMEM
.pz:        ld a, [hl+]
            ld [de], a
            inc e
            jr nz, .pz
            ld a, 1
            ldh [rSVBK], a
            jp sav_off
; a new save in A, then B (InitSRAMData)
sv_new:     ld hl, SV_A
            ld b, high(SV_LEN)
            xor a
.z:         ld [hl+], a
            ld [hl+], a
            inc l
            dec l
            jr nz, .z
            dec b
            jr nz, .z
            ld hl, SV_A + SV_NXT
            ld [hl], $FF
            ld hl, SV_A + SV_DIF
            ld a, 1
            ld [hl+], a
            ld [hl], 3
            inc hl
            ld [hl+], a
            ld [hl], a
            ld hl, SV_A + SV_PUZ
            ld a, $FF
.p:         ld [hl+], a
            inc l
            dec l
            jr nz, .p
            call sv_trial
            ld hl, SV_A                     ; (the marker last)
            ld de, sv_mark
            ld b, 4
.m:         ld a, [de]
            inc de
            ld [hl+], a
            dec b
            jr nz, .m
            jp sv_commit
; the trials' name, times ($95999 all) and high scores (SEGA): SRInit_YourBest, SRInit_Top5
sv_trial:   xor a
            ld [SV_A + SV_NAME], a
            ld hl, SV_A + SV_TT
            ld b, 28
.t:         call .tm
            dec b
            jr nz, .t
            ld hl, SV_A + SV_TOP
            ld b, 140
.e:         ld de, .nm
            ld c, 16
.n:         ld a, [de]
            inc de
            ld [hl+], a
            dec c
            jr nz, .n
            call .tm
            dec b
            jr nz, .e
            ret
.tm:        ld a, $99
            ld [hl+], a
            ld a, $59
            ld [hl+], a
            ld a, $09
            ld [hl+], a
            xor a
            ld [hl+], a
            ret
.nm:        db "SEGA", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0

; (trial.s) the trials' data gone (ClearTrialData)
sav_trz:    call sav_on
            call sv_trial
            call sv_commit
            jp sav_off
; the player's name (DE: 16 bytes) kept (r11's end: GetPlrName, the save written)
sav_nam:    call sav_on
            ld hl, SV_A + SV_NAME
            ld b, 16
.c:         ld a, [de]
            inc de
            ld [hl+], a
            dec b
            jr nz, .c
            call sv_commit
            jp sav_off
; ---- a field E of the save's first page -> A
sav_rd:     call sav_on
            ld d, high(SV_A)
            ld a, [de]
            jp sav_off
; the whole save into $D000 of the WRAM bank mapped (troom.s)
sav_get:    call sav_on
            ld hl, SV_A
            ld de, $D000
            ld b, high(SV_LEN)
.p:         ld a, [hl+]
            ld [de], a
            inc e
            jr nz, .p
            inc d
            dec b
            jr nz, .p
            jp sav_off
; ---- the trials' times (hundredths, seconds, minutes, packed decimal)
; the act's time (lvl_time: 30 steps a second; FramesToTimeBCD) -> E, D, C
tim_bcd:    ld a, [lvl_time]
            ld e, a
            ld a, [lvl_time + 1]
            ld d, a
            ld bc, 0
.m:         ld a, e
            sub low(1800)
            ld l, a
            ld a, d
            sbc high(1800)
            jr c, .s
            ld d, a
            ld e, l
            inc c
            jr .m
.s:         ld a, e
            sub 30
            ld l, a
            ld a, d
            sbc 0
            jr c, .h
            ld d, a
            ld e, l
            inc b
            jr .s
.h:         ld a, e                         ; (the step in the second x 3)
            add a, a
            add a, e
            call .d
            ld e, a
            ld a, b
            call .d
            ld d, a
            ret
.d:         ld h, 0
.t:         sub 10
            jr c, .u
            inc h
            jr .t
.u:         add a, 10
            swap h
            or h
            ret
; the best time of act E in mode B (0 TIME TRIAL, 1 ADVANCED) -> E, D, C
sav_tt:     call sav_on
            call sv_ttp
            ld e, [hl]
            inc l
            ld d, [hl]
            inc l
            ld c, [hl]
            jp sav_off
; HL = its place in the save (the RAM on)
sv_ttp:     ld a, b
            and a
            ld a, SV_TT
            jr z, .t
            ld a, SV_ADV
.t:         add a, e
            add a, e
            add a, e
            add a, e
            ld l, a
            ld h, high(SV_A)
            ret
; act E of mode B over (SaveActResult: SaveTrialTime, SaveTop5Time): its time the best one if below it, and among the
; five best with the player's name -> A its place (0-4; 5: not among them)
sav_trt:    push bc
            push de
            call tim_bcd
            ld hl, rs_t1
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], c
            pop de
            pop bc
            call sav_on
            call sv_ttp
            push de
            ld de, rs_t1
            call .lt
            pop de
            jr nc, .t
            push bc
            push de
            ld de, rs_t1
            ld c, 3
            call .cp
            pop de
            pop bc
.t:         ld a, b                         ; the act's five (20 bytes each: the name, the time)
            and a
            ld a, e
            jr z, .a
            add a, 14
.a:         ld hl, SV_A + SV_TOP
            ld bc, 100
            and a
            jr z, .p
.m:         add hl, bc
            dec a
            jr nz, .m
.p:         ld b, 0                         ; B: the place: after those below it
.k:         push hl
            ld de, 16
            add hl, de
            ld de, rs_t1
            call .ge
            pop hl
            jr nc, .in
            ld de, 20
            add hl, de
            inc b
            ld a, b
            cp 5
            jr nz, .k
            jr .w
.in:        push bc                         ; the ones from there on down one (the last is dropped)
            push hl
            ld a, 4
            sub b
            jr z, .n
            ld c, a                         ; (20 x those, from the end)
            add a, a
            add a, a
            add a, c
            add a, a
            add a, a
            ld c, a
            ld b, 0
            add hl, bc
            ld d, h
            ld e, l
            ld a, e
            add a, 20
            ld e, a
            jr nc, .nd
            inc d
.nd:        dec hl
            dec de
            ld a, [hl]
            ld [de], a
            dec c
            jr nz, .nd
.n:         pop hl
            ld de, SV_A + SV_NAME           ; the name (InitSRAMData's before one is given: SONIC), the time
            ld a, [de]
            and a
            jr nz, .nn
            ld de, sv_son
.nn:        ld c, 16
            call .cp
            ld de, rs_t1
            ld c, 3
            call .cp
            ld [hl], 0
            pop bc
.w:         push bc
            call sv_commit
            call sav_off
            pop bc
            ld a, b
            ret
.cp:        ld a, [de]
            inc de
            ld [hl+], a
            dec c
            jr nz, .cp
            ret
; carry: the time at DE below the one at HL (.lt) / the one at HL below that at DE (.ge); HL, DE kept
.lt:        push hl
            push de
            push bc
            ld b, 3
            and a
.l:         ld a, [hl+]
            ld c, a
            ld a, [de]
            inc de
            sbc a, c
            dec b
            jr nz, .l
            jr .r
.ge:        push hl
            push de
            push bc
            ld b, 3
            and a
.g:         ld a, [de]
            ld c, a
            inc de
            ld a, [hl+]
            sbc a, c
            dec b
            jr nz, .g
.r:         pop bc
            pop de
            pop hl
            ret
sv_son:     db "SONIC", 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
; the difficulty and Time Over as the player set them (a trial has its own)
sav_opt:    call sav_on
            ld a, [SV_A + SV_DIF]
            ld [opt_diff], a
            ld a, [SV_A + SV_TMO]
            ld [opt_tmo], a
            jp sav_off
; the settings, the emeralds and the puzzle's parts into the save (SaveConfigData)
sav_cfg:    ld b, 0
sav_cfb:    call sav_on
            call sv_cfg
            call sv_commit
            jp sav_off
sv_cfg:     ld hl, SV_A + SV_EMR
            ld a, b                         ; (B: the emerald the stage gave; not the title code's)
            or [hl]
            ld [hl+], a
            ld a, [opt_diff]
            ld [hl+], a
            ld a, [opt_lives]
            ld [hl+], a
            ld a, [opt_apo]
            ld [hl+], a
            ld a, [opt_tmo]
            ld [hl], a
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld hl, SV_A + SV_PUZ
            ld de, PUZMEM                   ; (and the finished boards' and pictures' marks: puz.s)
            ld b, 98
.p:         ld a, [de]
            inc de
            cp $FE                          ; (picked up in an act not over: not yet)
            jr nz, .k
            inc a
.k:         ld [hl+], a
            dec b
            jr nz, .p
            pop af
            ldh [rSVBK], a
            ret

; an ending seen (B: its bit; SetSeenBadEnd / SetSeenGoodEnd, SaveConfigData)
mv_seen:    call sav_on
            ld hl, SV_A + SV_SEEN
            ld a, [hl]
            or b
            ld [hl], a
            call sv_commit
            jp sav_off

; ---- after an act (Game_ActResult; game.s game_loop): the parts found kept, the save (SaveActResult: the next level,
; the highest of them), the special stage if won and the save again (Game_AfterSS); cur_level the next one
act_done:   ld a, [gmode]                   ; (a trial: back to its room, scr.s tra_go)
            and a
            jp nz, title_far
            ld a, [dm_on]
            and a
            jr nz, .nx
            ld a, 1
            call sav_pzk
            call sav_on
            call .next                      ; (GetNextLevel: after Last Utopia, Chaotic Space with every emerald)
            cp 13
            jr nz, .nl
            ld a, [ss_emr]
            and $3F
            cp $3F
            ld a, 13
            jr z, .nl
            dec a
.nl:        ld hl, SV_A + SV_NXT
            ld [hl-], a
            cp [hl]
            jr c, .m
            ld [hl], a
.m:         ld b, 0
            call sv_cfg
            call sv_commit
            call sav_off
            ld a, [ss_go]
            and a
            jr z, .nx
            ld hl, ss_run
            ld a, CARDB
            call far_call
            ld a, [ss_go]                   ; (the emerald's bit now, ss.s; the stage's start cleared it)
            ld b, a
            call sav_cfb
.nx:        call .next
            cp N_LEVELS + LVL_BASE
            jr c, .cl
            ld a, LVL_BASE
.cl:        sub LVL_BASE
            ld [cur_level], a
            ret
.next:      ld a, [cur_level]
            add a, LVL_BASE
            inc a
            ret
; KeepGotPuzParts: the parts picked up in the act ($FE): A = 1 each into the first free place of the stock (its
; number), 0 not found again ($FF)
sav_pz0:    xor a
sav_pzk:    ld c, a
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld hl, PUZMEM
.p:         ld a, [hl]
            cp $FE
            jr nz, .n
            ld a, c
            and a
            ld a, $FF
            jr z, .s
            push hl
            ld b, 0                         ; (B: the place; free: no part has its number)
.f:         ld hl, PUZMEM
.g:         ld a, [hl]
            cp b
            jr z, .t
            inc l
            ld a, l
            cp 96
            jr c, .g
            jr .h
.t:         inc b
            ld a, b
            cp 96
            jr c, .f
            ld b, $FF
.h:         ld a, b
            pop hl
.s:         ld [hl], a
.n:         inc l
            ld a, l
            cp 96
            jr c, .p
            pop af
            ldh [rSVBK], a
            ret

; ---- the save damaged in both copies: told, erased on the A Button (the display off before and after)
sv_error:   ld hl, SV_FONT                  ; (the game's own 8 x 8 font)
            ld de, $8000 + 16 * $20
            ld bc, 16 * $60
            call memcpy
            ld hl, $9800
            ld bc, 32 * 32
.c:         ld a, $20
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .c
            ld a, 1                         ; (attributes: palette 0)
            ldh [rVBK], a
            ld hl, $9800
            ld bc, 32 * 32
            call memclr
            xor a
            ldh [rVBK], a
            ldh [rSCX], a
            ldh [rSCY], a
            ld a, $80
            ldh [rBCPS], a
            xor a                           ; (white letters with their black edge, on black)
            ldh [rBCPD], a
            ldh [rBCPD], a
            cpl
            ldh [rBCPD], a
            ldh [rBCPD], a
            ld b, 4
            xor a
.pl:        ldh [rBCPD], a
            dec b
            jr nz, .pl
            ld hl, .txt
            ld de, $9800 + 32 * 4 + 1
.t:         ld a, [hl+]
            and a
            jr z, .d
            cp 1
            jr z, .nl
            ld [de], a
            inc de
            jr .t
.nl:        ld a, e
            and $E0
            add a, 32 + 1
            ld e, a
            jr nc, .t
            inc d
            jr .t
.d:         ld a, $91
            ldh [rLCDC], a
.r:         call .key                       ; (let go first)
            jr nz, .r
.k:         call .key
            jr z, .k
            jp lcd_off
.key:       ldh a, [rLY]                    ; the A Button, once a frame -> NZ
            cp 144
            jr nz, .key
.l2:        ldh a, [rLY]
            cp 144
            jr z, .l2
            ld a, $10
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and 1
            push af
            ld a, $30
            ldh [rP1], a
            pop af
            ret
.txt:       db "The save data in", 1, "this Game Pak is", 1, "damaged and cannot", 1, "be used.", 1, 1
            db "Press the A Button", 1, "to erase it and", 1, "start a new one.", 0
SV_FONT:    incbin_bytes FONT8
sav_end:
