; FF2 native engine: Save (bank 1). Our own code, FF2's rules from its save menu (0E/B1D7-B28F,
; fix:DA8F / DAC1): four files; saving only on the world map (FF2's message $40 otherwise); a file in
; use asks first (message $28, Yes / No), an empty one is written at once; FF2's own check bytes in
; the save page ($62FE = $5A, $62FF = the page's sum inverted), then message $2A.
; Cartridge RAM (Lot Check): file k at $A000 + $400 k in RAM bank 0: FF2's page ($300), then the
; native part (ext_page, $100) whose last 4 bytes are 'F' '2' and a 16-bit sum of the $3FC bytes
; before; RAM enabled only around each access. A file whose mark is there but whose sums are wrong
; is shown as damaged (it can be saved over).
; The screen: the chosen file's party (portraits, HP), gil and words above; the four files below.

SV_SUMMARY = $D800          ; each file's summary (64 bytes): state (0 empty, 1 in use, 2 damaged),
                            ;   portraits (4, $FF none), names (4 x 6), HP (4 x 2), gil (3), words
SVS_PORT   = 1
SVS_NAME   = 5
SVS_HP     = 29
SVS_GIL    = 37
SVS_WORDS  = 40
SVS_COL    = 41             ; the file's window colour: Config's flags, red, green, blue (ext_page 0-3)
SV_EXT_SUM = $3FC           ; (within a file)

section wram, $D6D8
sv_yes:     ds 1            ; Yes / No hand
sv_sum:     ds 2
sv_m:       ds 1
world_map:  ds 1            ; 1 on the world map (FF2's $2D bit 0 clear); set by the field

section bank 1, $7D00
save_run:   ld a, [world_map]
            and a
            jr nz, .ok
            jp sus_run                      ; (FF2 saves only on the world map: elsewhere a
.ok:        call sv_scan
.dr:        call sv_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, [sv_k]
            bit 7, b
            jr z, .nd
            inc a
.nd:        bit 6, b
            jr z, .nu
            dec a
.nu:        and 3
            ld hl, sv_k
            cp [hl]
            jr z, .l
            ld [hl], a
            jr .dr
.a:         call sv_sp                      ; in use or damaged: asked first
            ld a, [hl]
            and a
            jr z, .w
            call sv_ask
            jr nc, .dr
.w:         ld a, [f_veh]                      ; where the party is (0F/DA8F: $42, $27, $28 -> $6018,
            ld [save_page + $18], a         ;   $6010, $6011; saving is on the world map only):
            ld a, [f_x]                     ;   a loaded file starts there (owner 2026-12-04: it
            ld [save_page + $10], a         ;   started at sea)
            ld a, [f_y]
            ld [save_page + $11], a
            ld a, [sv_k]
            call sv_write
            call sv_scan
            ld a, 1                         ; (the files redrawn under the message, one fade for
            ld [scr_hold], a                ;   both: owner 2026-12-04, saving faded twice)
            call sv_draw
            xor a
            ld [scr_hold], a
            ld a, $2A                       ; Save complete!
            call msg_wait
            ret

; A = 4 sv_m + 2 (portrait columns 3, 7, 11, 15; HP ending in columns 5, 9, 13, 17)
sv_col:     ld a, [sv_m]
            add a, a
            add a, a
            add a, 2
            ret

; HL = the summary of file sv_k
sv_sp:      ld a, [sv_k]
; A = file -> HL = its summary
sv_sumk:    rrca
            rrca                            ; 64 k
            ld l, a
            ld h, high(SV_SUMMARY)
            ret

; message $28 with Yes / No: carry on Yes
sv_ask:     xor a
            ld [sv_yes], a
            ld a, $28
            ld c, 8
            ld e, 10
            call msg_at
sv_ynq:     ld hl, sv_yn                    ; (Yes / No on row 16 of the screen drawn so far)
            ld b, 32
            ld c, 16
            ld a, S_WHITE
            call tx
            ld b, 96
            ld c, 16
            ld a, S_WHITE
            call tx
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            call scr_show
.h:         ld a, [sv_yes]                  ; hand before Yes (x 15) or No (x 79)
            and a
            ld b, 15
            jr z, .x
            ld b, 79
.x:         ld c, 16 * 8 - 4
            call hand_at
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            jr nz, .no
            bit 0, b
            jr nz, .a
            and PAD_LEFT | PAD_RIGHT
            jr z, .l
            ld a, [sv_yes]
            xor 1
            ld [sv_yes], a
            jr .h
.a:         ld a, [sv_yes]
            and a
            jr nz, .no
            scf
            ret
.no:        and a
            ret

; ---- cartridge RAM (enabled only while used)
sram_on:    ld a, $0A
            ld [$0000], a
            xor a
            ld [$4000], a
            ret
sram_off:   xor a
            ld [$0000], a
            ret

; A = file -> DE = its address in cartridge RAM
sv_addr:    add a, a
            add a, a
            add a, $A0
            ld d, a
            ld e, 0
            ret

; FF2's check bytes in the save page (fix:DA8F: $62FE = $5A, $62FF = the sum of the page with
; $62FF = 0, inverted), the native mark and sum, then file A written
sv_write:   push af
            ld a, 1                         ; (the play time, in the summed part, held until the
            ld [pt_hold], a                 ;   file is written: the V-Blank's count landed between
                                            ;   the sum and the copy, and a save read back damaged;
                                            ;   owner, 2026-12-03)
            call fcall                      ; (this file's monsters, codes and best time into the
            db BEST_BANK                    ;   cartridge's record: the title's Extras)
            dw gx_save
            ld hl, save_page + $2FF
            ld [hl], 0
            dec hl
            ld [hl], $5A
            ld hl, save_page
            ld bc, $300
            ld d, 0
.s:         ld a, [hl+]
            add a, d
            ld d, a
            dec bc
            ld a, b
            or c
            jr nz, .s
            ld a, d
            cpl
            ld [save_page + $2FF], a
            ld a, $F2 & $FF                 ; the native mark ('F2': $F2, $02)
            ld [ext_page + $FC], a
            ld a, $02
            ld [ext_page + $FD], a
            ld hl, save_page                ; 16-bit sum of $D000-$D3FB (the save page and the
            ld bc, SV_EXT_SUM               ;   native part are one block in WRAM)
            call sv_sum16
            ld a, e
            ld [ext_page + $FE], a
            ld a, d
            ld [ext_page + $FF], a
            pop af
            call sv_addr
            call sram_on
            ld hl, save_page
            ld bc, $400
            call memcpy
            xor a
            ld [pt_hold], a
            jp sram_off

; HL, BC bytes -> DE = 16-bit sum
sv_sum16:   ld de, 0
.l:         ld a, [hl+]
            add a, e
            ld e, a
            jr nc, .n
            inc d
.n:         dec bc
            ld a, b
            or c
            jr nz, .l
            ret

; every file's summary (RAM on for the scan, off after)
sv_scan:    call sram_on
            xor a
.f:         push af
            call sv_one
            pop af
            inc a
            cp 4
            jr nz, .f
            jp sram_off

; file A (RAM on): state, then its party, gil and words
sv_one:     push af
            call sv_sumk
            push hl
            ld b, 64
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            pop hl
            pop af
            push hl
            call sv_addr                    ; DE = the file
            ld h, d
            ld l, $FC
            inc h
            inc h
            inc h                           ; (+ $3FC: the mark)
            ld a, [hl+]
            cp $F2
            jr nz, .empty
            ld a, [hl+]
            cp $02
            jr nz, .empty
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            push bc
            push de
            ld h, d
            ld l, e
            ld bc, SV_EXT_SUM
            call sv_sum16
            pop hl                          ; (HL = the file)
            pop bc
            ld a, e
            cp c
            jr nz, .bad
            ld a, d
            cp b
            jr nz, .bad
            push hl                         ; FF2's own check: the page's sum $FF, $62FE = $5A
            ld bc, $300
            ld d, 0
.c2:        ld a, [hl+]
            add a, d
            ld d, a
            dec bc
            ld a, b
            or c
            jr nz, .c2
            pop hl
            ld a, d
            inc a
            jr nz, .bad
            push hl
            ld de, $2FE
            add hl, de
            ld a, [hl]
            pop hl
            cp $5A
            jr nz, .bad
            ld d, h                         ; in use: its summary
            ld e, l
            pop hl
            ld [hl], 1
            push hl                         ; (its window colour: the file screen shows it)
            push de
            ld a, d
            add a, 3
            ld d, a
            ld bc, SVS_COL
            add hl, bc
            ld b, 4
.cc:        ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .cc
            pop de
            pop hl
            jp sv_info
.bad:       pop hl
            ld [hl], 2
            ret
.empty:     pop hl
            ret

; DE = the file (RAM on), HL = its summary (state set): portraits, names, HP, gil, words
sv_info:    push hl
            ld bc, SVS_PORT
            add hl, bc
            ld b, 0                         ; member k: record $100 + 64 k
.m:         push bc
            push hl
            ld a, b
            rrca
            rrca
            ld l, a
            ld h, 1
            add hl, de                      ; record 1
            push hl
            inc h                           ; present? ($6235 + 64 k bit 7)
            ld a, l
            add a, $35
            ld l, a
            ld a, [hl]
            pop hl
            bit 7, a
            ld a, $FF
            jr nz, .np
            inc hl
            ld a, [hl-]
            push de
            call portrait_id                ; (uses D)
            pop de
.np:        pop hl
            ld [hl+], a
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .m
            pop hl                          ; names and HP
            push hl
            ld bc, SVS_NAME
            add hl, bc
            ld b, 0
.n:         push bc
            push hl
            ld a, b
            rrca
            rrca
            add a, 2
            ld l, a
            ld h, 1
            add hl, de                      ; the name
            ld b, h
            ld c, l
            pop hl
            push de
            ld e, 6
.nc:        ld a, [bc]
            inc bc
            ld [hl+], a
            dec e
            jr nz, .nc
            pop de
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .n
            ld b, 0                         ; HP (follows the names)
.h:         push bc
            push hl
            ld a, b
            rrca
            rrca
            add a, 8
            ld l, a
            ld h, 1
            add hl, de
            ld b, h
            ld c, l
            pop hl
            ld a, [bc]
            inc bc
            ld [hl+], a
            ld a, [bc]
            ld [hl+], a
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .h
            ld b, d                         ; gil ($601C, 3 bytes)
            ld c, $1C
            ld a, [bc]
            inc bc
            ld [hl+], a
            ld a, [bc]
            inc bc
            ld [hl+], a
            ld a, [bc]
            ld [hl+], a
            ld c, $80                       ; words ($6080: 16, packed from the front)
            ld b, d
            ld e, 0
.k:         ld a, [bc]
            and a
            jr z, .kd
            inc e
            inc c
            ld a, e
            cp 16
            jr nz, .k
.kd:        ld [hl], e
            pop hl
            ret

sv_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 12
            call win
            ld b, 0
            ld c, 11
            ld d, 20
            ld e, 7
            call win
            ld a, $29                       ; Save to which number?
            ld b, 8
            ld c, 1
            ld d, S_WHITE
            call tx_sys
            call sv_sp                      ; the chosen file's party
            ld a, [hl]
            cp 1
            jp nz, .files
            xor a
            ld [sv_m], a
.pm:        call sv_sp                      ; portrait: columns 3 + 4 m, rows 4-7
            ld a, [sv_m]
            inc a
            add a, l
            ld l, a
            ld a, [hl]
            cp $FF
            jr z, .pn
            push af
            call sv_col
            inc a
            ld b, a
            ld c, 4
            pop af
            call portrait
            call sv_sp                      ; HP below, ending at the portrait's right edge
            ld a, [sv_m]
            add a, a
            add a, SVS_HP
            add a, l
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call sv_col
            add a, 4
            add a, a
            add a, a
            add a, a
            dec a
            ld b, a
            ld c, 8
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
.pn:        ld hl, sv_m
            inc [hl]
            ld a, [hl]
            cp 4
            jr nz, .pm
            ld hl, s_gil                    ; gil
            ld b, 8
            ld c, 9
            ld a, S_DIM | S_COND
            call tx
            call sv_sp
            ld a, SVS_GIL
            add a, l
            ld l, a
            ld b, 150
            ld c, 9
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num24
            ld hl, sv_wds                   ; words n/16
            ld b, 8
            ld c, 10
            ld a, S_DIM | S_COND
            call tx
            call sv_sp
            ld a, SVS_WORDS
            add a, l
            ld l, a
            ld l, [hl]
            ld h, 0
            call gl_clear
            call gl_num
            ld a, T_SLASH
            call gl_add
            ld hl, 16
            call gl_num
            ld b, 150
            ld c, 10
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_glv
.files:     xor a                           ; the four files: number, leader's name / Empty /
.f:         push af                         ;   Damaged
            ld b, a
            add a, 12
            ld c, a
            ld a, b
            add a, T_DIGIT0 + 1
            ld [nb], a
            xor a
            ld [nb + 1], a
            push bc
            ld hl, nb
            ld b, 20
            ld a, S_WHITE
            call tx
            pop bc
            ld a, b
            call sv_sumk
            ld a, [hl]
            ld b, 32
            and a
            jr nz, .u
            ld hl, sv_empty
            ld a, S_DIM
            call tx
            jr .fn
.u:         cp 2
            jr nz, .nm
            ld hl, sv_dmg
            ld a, S_GOLD
            call tx
            jr .fn
.nm:        push bc                         ; the first member present
            ld de, SVS_NAME
            push hl
            add hl, de
            ld d, h
            ld e, l
            pop hl
            inc hl
            ld b, 4
.fm:        ld a, [hl+]
            cp $FF
            jr nz, .fg
            ld a, e
            add a, 6
            ld e, a
            jr nc, .fe
            inc d
.fe:        dec b
            jr nz, .fm
.fg:        ld h, d
            ld l, e
            pop bc
            ld e, 6
            ld a, S_WHITE
            call tx_n
.fn:        pop af
            inc a
            cp 4
            jr nz, .f
            call scr_show
            ld a, [sv_k]                    ; the hand before the number
            add a, 12
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 2
            jp hand_at

; ---- the suspend point (FF1's convenience): anywhere but the world map, the game as it is (the save
; page, the native part, the field's state $DF00-$DF7F) in cartridge RAM $B000 (bank 0) with a mark
; and a 16-bit sum; the title offers to continue from it
SUS        = $B000
SUS_FLD    = $B400
SUS_STK    = $B480          ; the field's map stack (fld.s F_STK, 40 levels)
SUS_MARK   = $B4F8          ; 'S' '3', then the sum of $B000-$B4F7
sus_run:    call scr_new
            ld bc, 0 * 256 + 4
            ld de, 20 * 256 + 14
            call win
            ld hl, sus_q
            ld bc, 16 * 256 + 6
            ld a, S_WHITE
            call tx
            ld bc, 16 * 256 + 8
            ld a, S_DIM
            call tx
            ld bc, 16 * 256 + 9
            ld a, S_DIM
            call tx
            xor a
            ld [sv_yes], a
            call sv_ynq
            ret nc
            call sus_write
            call scr_new
            ld bc, 0 * 256 + 6
            ld de, 20 * 256 + 5
            call win
            ld hl, sus_done
            ld bc, 16 * 256 + 8
            ld a, S_WHITE
            call tx
            call scr_show
            ld b, $FF
            call hand_at
.w:         call wait_frame
            ld a, [pad_new]
            and PAD_A | PAD_B
            jr z, .w
            ret
; the game -> the suspend point
sus_write:  call fcall                      ; (as a save: into the cartridge's record)
            db BEST_BANK
            dw gx_save
            call sram_on
            ld hl, save_page
            ld de, SUS
            ld bc, $400
            call memcpy
            ld hl, f_map
            ld de, SUS_FLD
            ld bc, $80
            call memcpy
            ld hl, F_STK
            ld de, SUS_STK
            ld bc, 3 * F_DEPN
            call memcpy
            ld a, $53
            ld [SUS_MARK], a
            ld a, $33
            ld [SUS_MARK + 1], a
            ld hl, SUS
            ld bc, SUS_MARK - SUS
            call sv_sum16
            ld a, e
            ld [SUS_MARK + 2], a
            ld a, d
            ld [SUS_MARK + 3], a
            jp sram_off
; carry: a whole suspend point is there
sus_check:  call sram_on
            ld a, [SUS_MARK]
            cp $53
            jr nz, .no
            ld a, [SUS_MARK + 1]
            cp $33
            jr nz, .no
            ld hl, SUS
            ld bc, SUS_MARK - SUS
            call sv_sum16
            ld a, [SUS_MARK + 2]
            cp e
            jr nz, .no
            ld a, [SUS_MARK + 3]
            cp d
            jr nz, .no
            call sram_off
            scf
            ret
.no:        call sram_off
            and a
            ret
; the suspend point -> the game
sus_load:   call sram_on
            ld hl, SUS
            ld de, save_page
            ld bc, $400
            call memcpy
            ld hl, SUS_FLD
            ld de, f_map
            ld bc, $80
            call memcpy
            ld hl, SUS_STK
            ld de, F_STK
            ld bc, 3 * F_DEPN
            call memcpy
            jp sram_off

sus_q:      db @"Make a suspend point?", 0
            db @"Continue from it on", 0
            db @"the title screen.", 0
sus_done:   db @"Suspend point made.", 0
sv_yn:      db @"Yes", 0
            db @"No", 0
sv_wds:     db @"Words", 0
sv_empty:   db @"Empty", 0
sv_dmg:     db @"Damaged", 0
