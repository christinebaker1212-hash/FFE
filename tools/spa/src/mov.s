; ---- Sonic Pocket Adventure for Game Boy Color: the endings (DoBadEnding, DoGoodEnding) and the docking scene
; (CSIntro_*): pictures made ready at build time from the owner's ROM (ending.py, movie.py), 60 a second. A record per
; picture: what its V-Blank does (the OAM page, palettes, scroll, copies to VRAM: tiles ahead of time, the map with its
; picture) and what comes before it here (sounds, the credits' names: tiles into their buffers, the window's map).
;   length (0: on in the next bank), F: bit 0 sounds (count, numbers), 1 tiles (count, WRAM bank, address high, (slot,
;   tile (2)) each), 2 the window's map (row (2), address), 3 the way to skip (kind; bank, address for the
;   bad ending, for the good one), 4 a jump (1: in the good ending only; bank, address), 5 the end, 6 the palettes by rows (bank, address, page); then the V-Blank's part: V: bit 0 OAM (bank (2), page), 1 / 2 BG / OBJ palettes (bank
;   (2), address), 3 / 4 / 5 SCX / SCY / WX, 6 the palettes by rows' page (0: none), 7 copies (count, 7 bytes each: bank, bit 0 its bit 8, bit 1 VRAM bank,
;   bit 7 from WRAM; the four address bytes; blocks less 1)

MV_REC     = $C800                 ; the record (255 bytes at most; sv_bk, dcopy's bank, is at $C91C)
MV_RAM     = $C920                 ; the interrupts' routines, copied (up to $CAFF)
MV_NMAP    = $CB00                 ; the window's two maps being made (movie.py NAMES_AT; to $CF7F)
mv_rdy     = $CF80                 ; a record waits for the V-Blank
mv_v       = $CF81                 ; (2) its V-Blank's part
mv_bk      = $CF83                 ; the next record: bank (- 256), address (2)
mv_at      = $CF84
mv_sk      = $CF86                 ; the way to skip: 0 none, 1 once the ending was seen, 2 always; bank, address (2)
mv_kd      = $CF8A                 ; the movie (0 the bad ending, 1 the good one, 2 the docking)
mv_see     = $CF8B                 ; this ending seen before
mv_t       = $CF8C                 ; (4)
mv_f       = $CF90
mv_bp      = $CF91                 ; the palettes by rows: their page in WRAM 6 (0: none); the next entry (2). An entry:
mv_bq      = $CF92                 ;   its line, BCPS (or $FF: the sound's line), 16 bytes: two palettes, written in that
                                   ;   line's H-Blank; after the last a line again
MV_BLEN    = 16 * 18 + 2 + 1

section bank MOVB, $4000
; the endings (game.s .clear, after Last Utopia): no way back; the movie, seen (SetSeenBadEnd, SaveConfigData), then the
; SEGA screen (Game_End)
mv_end:     ld a, 0
            call mv_play
            ld b, 1
            jr mv_over
; ... after Chaotic Space (SetSeenGoodEnd)
mv_good:    ld a, 1
            call mv_play
            ld b, 2
mv_over:
            ld hl, mv_seen
            ld a, SAVEB
            call far_call
            jp title_far

; the docking scene (game.s .clear, every Emerald won): the screen black before and after it
mv_dock:    ld a, 2
; a movie: A its number. The screen all white or black already, as it begins (its palettes stay so)
mv_play:    ld [mv_kd], a
            push af
            ld e, SV_SEEN
            ld hl, sav_rd
            ld a, SAVEB
            call far_call
            ld b, a
            pop af
            and a                           ; (bit 0 the bad ending, 1 the good one)
            ld a, b
            jr z, .b
            rrca
.b:         and 1
            ld [mv_see], a
            di
            ldh a, [rHDMA5]                 ; (an H-Blank copy still running: stopped)
            rlca
            jr c, .nh
            xor a
            ldh [rHDMA5], a
.nh:        ldh a, [rLY]                    ; a whole V-Blank
            cp 144
            jr nz, .nh
            xor a
            ldh [rSTAT], a
            ld a, 1
            ldh [rSVBK], a
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            call hram_dma
            ld a, 255                       ; (the window off to the right)
            ldh [rWX], a
            xor a
            ldh [rWY], a
            ld a, $E7                       ; the window's map $9C00, tiles $8800, 8 x 16 sprites
            ldh [rLCDC], a
            ld hl, mv_ram
            ld de, MV_RAM
            ld bc, mv_ram_end - mv_ram
            call memcpy
            ld a, $C3
            ld [stat_vec], a
            ldh [vbl_vec], a
            ld a, low(MV_RAM + mv_stat - mv_ram)
            ld [stat_vec + 1], a
            ld a, high(MV_RAM + mv_stat - mv_ram)
            ld [stat_vec + 2], a
            ld a, low(MV_RAM + mv_vbl - mv_ram)
            ldh [vbl_vec + 1], a
            ld a, high(MV_RAM + mv_vbl - mv_ram)
            ldh [vbl_vec + 2], a
            xor a
            ld [mv_rdy], a
            ld [mv_sk], a
            ld [mv_bp], a
            ldh [rIF], a
            ld a, [mv_kd]                   ; (its first record)
            ld hl, MV_LIST
            ld c, a
            add a, a
            add a, c
            ld c, a
            ld b, 0
            add hl, bc
            ld de, mv_bk
            ld bc, 3
            call memcpy
            ld a, HUD_TOP
            ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            ld a, 3
            ldh [rIE], a
            ei
; ---- a picture: its record, what comes before the V-Blank, the V-Blank, the keys
.l:         call mv_get
            ld hl, MV_REC
            ld a, [hl+]
            ld [mv_f], a
            ld b, a
            bit 0, b
            jr z, .ns
            push hl                         ; (the sounds: after the V-Blank)
            ld a, [hl+]
            add a, a
            add a, l
            ld l, a
            pop de
            ld a, e
            ld [mv_t], a
.ns:        bit 1, b
            call nz, mv_tiles
            ld a, [mv_f]
            bit 2, a
            call nz, mv_map
            ld a, [mv_f]
            bit 3, a
            jr z, .nk
            ld de, mv_sk
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [mv_kd]                   ; (the good ending's: the second)
            and a
            jr z, .k0
            inc hl
            inc hl
            inc hl
.k0:        ld b, 3
.k:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .k
            ld a, [mv_kd]
            and a
            jr nz, .nk
            inc hl
            inc hl
            inc hl
.nk:        ld a, [mv_f]
            bit 4, a
            jr z, .nj
            ld a, [mv_kd]
            cp [hl]                         ; (0 always, 1 in the good ending)
            inc hl
            jr nc, .j0
            inc hl
            inc hl
            inc hl
            jr .nj
.j0:        ld de, mv_bk
            ld b, 3
.j:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .j
.nj:        ld a, [mv_f]
            bit 6, a
            jr z, .nw
            ld a, [hl+]
            ld [sv_bk], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            push hl
            ld h, b
            ld l, c
            ld d, a
            ld e, 0
            ld bc, MV_BLEN
            ld a, 6
            ldh [rSVBK], a
            call dcopy
            ld a, 1
            ldh [rSVBK], a
            pop hl
.nw:        ld a, l
            ld [mv_v], a
            ld a, h
            ld [mv_v + 1], a
            ld a, 1
            ld [mv_rdy], a
.w:         di                              ; (as main.s wait_chg)
            ld a, [mv_rdy]
            and a
            jr z, .wx
            halt
            nop
            ei
            jr .w
.wx:        ei
            ld a, [mv_f]
            rrca
            jr nc, .nq
            ld h, high(MV_REC)
            ld a, [mv_t]
            ld l, a
            ld b, [hl]
            inc l
.q:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            ld l, e
            ld h, a
            call snd_play
            pop hl
            dec b
            jr nz, .q
.nq:        ld a, [mv_f]
            bit 5, a
            jr nz, .end
            call read_pad
            ldh a, [pad_new]
            bit 4, a                        ; A: on to what follows, where it may
            jr z, .l
            ld a, [mv_sk]
            and a
            jr z, .l
            dec a
            jr nz, .sk
            ld a, [mv_see]
            and a
            jr z, .l
.sk:        xor a
            ld [mv_sk], a
            ld hl, mv_sk + 1
            ld de, mv_bk
            ld bc, 3
            call memcpy
            jp .l
.end:       di                              ; the interrupts' own routines back, the window off
            xor a
            ldh [rSTAT], a
            ldh [rIF], a
            ldh [rw_k], a
            ld a, $C3
            ld [stat_vec], a
            ldh [vbl_vec], a
            ld a, low(stat_isr)
            ld [stat_vec + 1], a
            ld a, HUD_TOP
            ldh [rLYC], a
            ld a, high(stat_isr)
            ld [stat_vec + 2], a
            ld a, low(vbl_isr)
            ldh [vbl_vec + 1], a
            ld a, high(vbl_isr)
            ldh [vbl_vec + 2], a
            ldh a, [rLCDC]
            and $9F
            ldh [rLCDC], a
            ld a, $40
            ldh [rSTAT], a
            ei
            ret
; the next record -> MV_REC (its length left out)
mv_get:     ld a, [mv_bk]
            ld [sv_bk], a
            ld hl, mv_at
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld de, MV_REC
            ld bc, 1
            call dcopy
            pop hl
            ld a, [MV_REC]
            and a
            jr z, .nb
            ld c, a
            ld b, 0
            inc hl
            ld de, MV_REC
            call dcopy
            ld a, l
            ld [mv_at], a
            ld a, h
            ld [mv_at + 1], a
            ret
.nb:        ld hl, mv_bk                    ; (the bank's end)
            inc [hl]
            xor a
            ld [mv_at], a
            ld a, $40
            ld [mv_at + 1], a
            jr mv_get
; the names' new tiles into their phase's buffer: HL the list, on after it
mv_tiles:   ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ldh [rSVBK], a
            ld a, [hl+]
            ld [mv_t + 1], a
.l:         push bc
            ld a, [hl+]                     ; the slot x 16
            swap a
            ld b, a
            and $F0
            ld e, a
            ld a, b
            and $0F
            ld b, a
            ld a, [mv_t + 1]
            add a, b
            ld d, a
            ld a, [hl+]                     ; the tile: 1024 a bank
            ld c, a
            ld a, [hl+]
            push hl
            ld b, a
            rrca
            rrca
            and $3F
            add a, MV_TILB
            ld [sv_bk], a
            ld a, b
            and 3
            ld h, a
            ld l, c
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            set 6, h
            ld bc, 16
            call dcopy
            pop hl
            pop bc
            dec b
            jr nz, .l
            ld a, 1
            ldh [rSVBK], a
            ret
; the window's map for a roll: 18 rows of 10 tiles, their pixel rows 8 apart from the one at HL on
mv_map:     ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            ld d, a
            ld a, 18
.l:         ld [mv_t + 1], a
            push bc
            push de
            ld a, b                         ; (1024 rows a bank, 16 bytes each)
            rrca
            rrca
            and $3F
            add a, MV_ROWB
            ld [sv_bk], a
            ld a, b
            and 3
            ld h, a
            ld l, c
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            set 6, h
            ld bc, 10
            call dcopy
            pop de
            ld hl, 32
            add hl, de
            ld d, h
            ld e, l
            pop bc
            ld a, c
            add a, 8
            ld c, a
            jr nc, .h
            inc b
.h:         ld a, [mv_t + 1]
            dec a
            jr nz, .l
            pop hl
            ret

; ---- in WRAM (they map the data's banks): the line interrupt, the frame's sound (as view.s stat_isr)
mv_ram:
mv_stat:    push af
            ld a, [mv_bp]
            and a
            jr z, .snd
            push bc
            push hl
            ldh a, [rSVBK]
            ld b, a
            ld a, 6
            ldh [rSVBK], a
            ld a, [mv_bq]
            ld l, a
            ld a, [mv_bq + 1]
            ld h, a
            inc hl
            ld a, [hl+]
            cp $FF
            jr z, .n
            ldh [rBCPS], a
            ld c, low(rBCPD)
.w:         ldh a, [rSTAT]                  ; (the line's H-Blank)
            and 3
            jr nz, .w
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
.n:         ld a, [hl]                      ; the next one's line
            ldh [rLYC], a
            ld a, l
            ld [mv_bq], a
            ld a, h
            ld [mv_bq + 1], a
            ld a, b
            ldh [rSVBK], a
            dec hl
            ld a, [hl]                      ; ($FF: this was the sound's)
            pop hl
            pop bc
            inc a
            jr nz, .x
.snd:       xor a
            ld [MBC5_BANKH], a
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
.x:         pop af
            reti
; the V-Blank: the record's part
mv_vbl:     push af
            ldh a, [vbl_cnt]
            inc a
            ldh [vbl_cnt], a
            ld a, [mv_rdy]
            and a
            jr nz, .go
            call MV_RAM + mv_top - mv_ram
            pop af
            reti
.go:        push bc
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            xor a
            ld [mv_rdy], a
            ld hl, mv_v
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]
            ld b, a
            bit 0, b
            jr z, .no
            ld a, [hl+]
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld [MBC5_BANKH], a
            ld a, [hl+]
            call hram_dma + 2
.no:        bit 1, b
            jr z, .nb
            ld c, low(rBCPS)
            call MV_RAM + mv_pal - mv_ram
.nb:        bit 2, b
            jr z, .np
            ld c, low(rOCPS)
            call MV_RAM + mv_pal - mv_ram
.np:        bit 3, b
            jr z, .n3
            ld a, [hl+]
            ldh [rSCX], a
.n3:        bit 4, b
            jr z, .n4
            ld a, [hl+]
            ldh [rSCY], a
.n4:        bit 5, b
            jr z, .n5
            ld a, [hl+]
            ldh [rWX], a
.n5:        bit 6, b
            jr z, .n6
            ld a, [hl+]
            ld [mv_bp], a
            and a
            jr nz, .n6
            ld a, HUD_TOP
            ldh [rLYC], a
.n6:        call MV_RAM + mv_top - mv_ram
            bit 7, b
            jr z, .x
            ld a, [hl+]
            ld b, a
.r:         ld a, [hl+]                     ; a copy
            ld e, a
            ld a, [hl+]
            ld d, a
            rrca
            ldh [rVBK], a
            bit 7, d
            ld a, e
            jr z, .rom
            ldh [rSVBK], a
            jr .s
.rom:       ld [MBC5_BANKL], a
            ld a, d
            and 1
            ld [MBC5_BANKH], a
.s:         ld a, [hl+]
            ldh [rHDMA1], a
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl+]
            ldh [rHDMA3], a
            ld a, [hl+]
            ldh [rHDMA4], a
            ld a, [hl+]
            ldh [rHDMA5], a
            dec b
            jr nz, .r
.x:         ldh a, [cur_rb]
            ld [MBC5_BANKL], a
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop af
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            pop af
            reti
; the palettes by rows from the top again
mv_top:     ld a, [mv_bp]
            and a
            ret z
            ld [mv_bq + 1], a
            xor a
            ld [mv_bq], a
            ld a, 11                        ; (movie.py BANDS: the first one's)
            ldh [rLYC], a
            ret
; 64 bytes of palettes (their bank and address at HL) -> the port C (its index at C)
mv_pal:     ld a, [hl+]
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld [MBC5_BANKH], a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            ld h, a
            ld l, e
            ld a, $80
            ldh [c], a
            inc c
            ld d, 8
.l:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec d
            jr nz, .l
            pop hl
            ret
mv_ram_end:
MV_LIST:    incbin_bytes MV_LISTB
mv_code_end:
