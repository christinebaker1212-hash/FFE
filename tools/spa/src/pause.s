section bank CARDB, ssr_end
; ---- the pause in a level (pause.c: CheckPauseBtn, ShowPause_Story, LoadPause_Box, ShowP_Stry_Tmr0, UnpauseGame).
; The NGPC's Option (Start here) pauses the game with sound $88 while the level plays (Game_StartPlay's
; PauseEnable_Set until the level's state changes or the player dies: here no card, no demo, no death, level state
; 0); the game stops, the music goes on; Option again ends it. Its box: three rows of the small font's space tile
; with PAUSE in the middle one (column 8, the plane scrolled 4 pixels left), in front of everything on lines 64-87
; (the port's lines; the NGPC's timer at line 65) by a timer interrupt that scrolls plane 2 to it.
; Here the window layer on those lines, its map rows 0-2 of the hidden BG map (not shown; the next map copy
; rewrites it whole before it shows: view.s map_copy), its 7 tiles (build.py pause_data: the space and the six
; cells PAUSE crosses, from the owner's ROM) in cache slots no cell on the screen uses (saved, put back after),
; priority over the sprites, and BG palette 7 swapped for the box's colours (the level's plane-2 palette 0:
; white, grey, black) in the H-Blank before line 64 and back after line 87.

PZ_SAV     = $D700                  ; (WRAM 2: the card's / the act results' room, unused while the level plays)
PZ_PAL     = $D670                  ; (PZ_SAV: the slots' tiles as they were, 7 or 10 x 16); palette 7 as it was
PZ_BOX     = $D678                  ; the box's palette
PZ_SL      = $D680                  ; the slots: tile, attribute bank bit (8: VRAM bank 1)
PZ_BM      = $D6A0                  ; the slots the screen's cells use (512 bits)
PZ_K       = $D6E0                  ; (scratch)
PZ_T       = $D6E1
PZ_RAM     = $D800                  ; the line interrupt's copy
PZ_N       = $D6E2                  ; the box (pz_sty / pz_dul, 7 bytes): its slots, its map's cells, its first line,
PZ_CN      = $D6E3                  ;   its last, its tiles, its map (duel only)
PZ_Y0      = $D6E4
PZ_Y1      = $D6E5
PZ_TI      = $D6E6
pz_hf      = $D6E8                  ; (the step's half)
pz_cr      = $D6E9                  ; Pause_SelEntry
; The trials' box (LoadPause_Duel, PauseMenu_Duel, PModeDuel_Confirm): five rows (the timer at line 57), TRY AGAIN and
; RETIRE; up / down (sound $85) go round, A (sound $84): 40 steps, the cursor flashing, black over the last 15 (the
; story's fade, bgc.s fd_step), then the act again or its end (byte_67D3 5 / 6)
pz_isr     = PZ_RAM + pzisr - pzram

; game.s game_loop, after the step's wait for its V-Blank: Option pressed -> the pause, until pressed again
pz_chk:     call pz_pad
            ld a, [gmode]                   ; (no pause in a duel: 3)
            cpl
            and 3
            ret z
            ld a, [pz_req]                  ; (or a press the step before that had to wait)
            or b
            ret z
            xor a
            ld [pz_req], a
            ld a, [dm_on]                   ; (PauseEnable: the play, not the demo, the card, a death, the act's end)
            ld hl, cd_on
            or [hl]
            ld hl, death
            or [hl]
            ld hl, lvl_state
            or [hl]
            ret nz
            ld a, [co_st]                   ; (the spare time's coroutine stopped by this V-Blank, game.s: its
            cp 2                            ;   rest first, the pause the next step)
            jr z, .wt
            ldh a, [map_fl]                 ; a map copy still going on: the next step
            ld hl, hd_attr
            or [hl]
            jr nz, .wt
            ldh a, [rHDMA5]
            rlca
            jr c, pz_go
.wt:        ld a, 1
            ld [pz_req], a
            ret

; B: Start pressed since the last look (8), else 0
pz_pad:     ldh a, [rP1]                    ; (the row chosen kept: the player's step made ahead may have been stopped
            and $30                         ;   in the middle of read_pad: it read no keys for a step)
            ld c, a
            ld a, $10                       ; (the buttons' row: Start is bit 3)
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ld b, a
            ld a, c
            ldh [rP1], a
            ld a, b
            and $0F                         ; (A + B + Select + Start: the soft reset, here too)
            jr nz, .k
            di
            jp soft_rst
.k:         ld a, b
            cpl
            and 8
            ld hl, pz_prv
            ld b, a
            xor [hl]
            ld [hl], b
            and b
            ld b, a
            ret

; VRAM free to use (modes 0 and 1: then mode 2 too, at least 80 dots), interrupts off until the access is done
pz_vw:      di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ret

; HL = tile A's VRAM address ($8800 mode)
pz_ta:      ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            bit 7, a
            ld a, $90
            jr z, .l
            ld a, $80
.l:         add a, h
            ld h, a
            ret

pz_go:      ld hl, $88                      ; PlaySound $88
            call snd_play
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, PZ_BM
            ld b, 64
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            ldh a, [rSCY]                   ; the screen's cells (19 rows, 21 columns of the shown map): their slots
            rrca
            rrca
            rrca
            and 31
            ld d, a                         ; (D the row)
            ld b, 19
.r:         push bc
            ldh a, [rSCX]
            rrca
            rrca
            rrca
            and 31
            ld e, a                         ; (E the column)
            ld b, 21
.k:         ld a, d                         ; HL = the shown map + 32 row + column
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, e
            and 31
            or l
            ld l, a
            ldh a, [map_bk]
            xor $98 ^ $9C
            add a, h
            ld h, a
            call pz_vw
            ld c, [hl]                      ; (the tile)
            ld a, 1
            ldh [rVBK], a
            ld h, [hl]                      ; (its bank: attribute bit 3)
            xor a
            ldh [rVBK], a
            ei
            ld a, h
            and 8                           ; slot = bank << 8 | tile: byte bank << 5 | tile >> 3, bit tile & 7
            add a, a
            add a, a
            ld h, a
            ld a, c
            rrca
            rrca
            rrca
            and 31
            or h
            add a, low(PZ_BM)
            ld l, a
            ld h, high(PZ_BM)
            ld a, c
            and 7
            ld c, a
            ld a, 1
            jr z, .s
.sh:        add a, a
            dec c
            jr nz, .sh
.s:         or [hl]
            ld [hl], a
            inc e
            dec b
            jr nz, .k
            pop bc
            inc d
            dec b
            jr nz, .r
            ld hl, pz_sty                   ; (the box: the story's or the trials')
            ld a, [gmode]
            and a
            jr z, .bx
            ld hl, pz_dul
.bx:        ld de, PZ_N
            ld bc, 6
            call memcpy
            ld hl, PZ_BM                    ; the first slots none of them uses
            ld de, PZ_SL
            ld a, [PZ_N]
            ld b, a                         ; (B to find, C the tile)
            ld c, 0
.fy:        ld a, l
            sub low(PZ_BM)
            and 32
            rrca
            rrca
            ld [PZ_T], a                    ; (the bank bit: the bitmap's second half)
            ld a, [hl+]
            push hl
            ld h, 8
.fb:        rrca
            jr c, .fu
            ld l, a
            ld a, c
            ld [de], a
            inc de
            ld a, [PZ_T]
            ld [de], a
            inc de
            ld a, l
            dec b
            jr z, .fd
.fu:        inc c
            dec h
            jr nz, .fb
            pop hl
            jr .fy
.fd:        pop hl
            xor a                           ; each slot's tile saved, the box's written
            ld [PZ_K], a
.t:         ld a, [PZ_K]
            add a, a
            add a, low(PZ_SL)
            ld l, a
            ld h, high(PZ_SL)
            ld a, [hl+]
            ld c, [hl]
            call pz_ta
            ld a, c
            rrca
            rrca
            rrca
            ldh [rVBK], a
            ld a, [PZ_K]
            swap a
            ld e, a
            ld d, high(PZ_SAV)              ; (PZ_SAV + 16 k)
            push hl
            ld c, a
            ld hl, PZ_TI
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld b, 0
            add hl, bc
            ld b, h
            ld c, l
            pop hl
            ld a, 8
.q:         push af
            call pz_vw
            ld a, [hl]
            ld [de], a
            inc de
            ld a, [bc]
            ld [hl+], a
            inc bc
            ld a, [hl]
            ld [de], a
            inc de
            ld a, [bc]
            ld [hl+], a
            inc bc
            ei
            pop af
            dec a
            jr nz, .q
            xor a
            ldh [rVBK], a
            ld hl, PZ_K
            inc [hl]
            ld a, [PZ_N]
            cp [hl]
            jr nz, .t
            ldh a, [map_bk]                 ; the window's cells: rows 0-2 (0-4) of the hidden map
            ld h, a
            ld l, 0
            ld d, 0                         ; (D the cell)
.wc:        ld e, 0                         ; (its tile: the space, PAUSE's six in the middle row's 7-12)
            ld a, [gmode]
            and a
            jr nz, .wd
            ld a, d
            sub 26
            cp 7
            jr nc, .w0
            ld e, a
            jr .w0
.wd:        ld a, low(pz_datd + 160)        ; (the trials': its map)
            add a, d
            ld c, a
            ld a, high(pz_datd + 160)
            adc a, 0
            ld b, a
            ld a, [bc]
            ld e, a
.w0:        call pz_cel
            inc d
            ld a, l
            and 31
            cp 20
            jr nz, .wn
            ld bc, 12
            add hl, bc
.wn:        ld a, [PZ_CN]
            cp d
            jr nz, .wc
            ld e, 0                         ; palette 7 as it is
            ld hl, PZ_PAL
.pl:        call pz_vw
            ld a, e
            or $38
            ldh [rBCPS], a
            ldh a, [rBCPD]
            ei
            ld [hl+], a
            inc e
            ld a, e
            cp 8
            jr c, .pl
            ld hl, pz_dat                   ; the box's
            ld de, PZ_BOX
            ld bc, 8
            call memcpy
            ld hl, pzram                    ; the line interrupt
            ld de, PZ_RAM
            ld bc, pzram_end - pzram
            call memcpy
            call wait_one                   ; shown from the next frame
            di
            ld hl, pzent
            ld de, stat_vec
            ld bc, pzent_end - pzent
            call memcpy
            ld a, [PZ_Y0]
            ldh [rWY], a
            xor a
            ld [pz_cd], a
            ld [pz_cr], a
            ld [pz_hf], a
            call pz_cur
            ld a, 7
            ldh [rWX], a
            ldh a, [map_bk]
            cp $9C
            ldh a, [rLCDC]
            jr nz, .m
            set 6, a
.m:         set 5, a
            ldh [rLCDC], a
            ei
.lp:        call wait_one                   ; paused: the window on again in each V-Blank, Option looked at
            ldh a, [rLCDC]
            set 5, a
            ldh [rLCDC], a
            ld a, [gmode]
            and a
            jr z, .st
            call pz_men
            jr c, .un
            ld a, [pz_cd]                   ; (a choice made: nothing stops it)
            and a
            jr nz, .lp
.st:        call pz_pad
            ld a, b
            and a
            jr z, .lp
.un:        ldh a, [rLCDC]                  ; UnpauseGame: the window off, palette 7, the line interrupt, the slots
            and $9F
            ldh [rLCDC], a
            ld a, $80 | $38
            ldh [rBCPS], a
            ld hl, PZ_PAL
            ld b, 8
.pr:        ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .pr
            ld hl, stat_vec
            ld a, $C3
            ld [hl+], a
            ld a, low(stat_isr)
            ld [hl+], a
            ld [hl], high(stat_isr)
            xor a
            ld [PZ_K], a
.g:         ld a, [PZ_K]                    ; (general DMA from PZ_SAV, a tile each)
            add a, a
            add a, low(PZ_SL)
            ld l, a
            ld h, high(PZ_SL)
            ld a, [hl+]
            ld c, [hl]
            call pz_ta
            ld a, c
            rrca
            rrca
            rrca
            ldh [rVBK], a
            ld a, high(PZ_SAV)
            ldh [rHDMA1], a
            ld a, [PZ_K]
            swap a
            ldh [rHDMA2], a
            ld a, h
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            xor a
            ldh [rHDMA5], a
            ld hl, PZ_K
            inc [hl]
            ld a, [PZ_N]
            cp [hl]
            jr nz, .g
            xor a
            ldh [rVBK], a
            ld a, [pz_cd]                   ; (a trial's choice: its count over)
            and a
            jr nz, .ch
            ldh a, [vbl_cnt]                ; (the step goes on in this V-Blank)
            ldh [vbl_last], a
            pop af
            ldh [rSVBK], a
            ret
.ch:        ld sp, $C800
            xor a
            ld [pz_cd], a
            ld a, SCR_BANK
            ldh [hbank], a
            ld a, [pz_cr]                   ; byte_67D3: 5 the level from its start, 6 Game_End (scr.s tra_go)
            ld b, a
            ld a, 1
            ldh [rSVBK], a
            ld a, b
            and a
            jp z, level_new
            jp title_far
; the box's cell at HL (the next one after): its tile's slot E
pz_cel:     ld a, e
            add a, a
            add a, low(PZ_SL)
            ld c, a
            ld b, high(PZ_SL)
            call pz_vw
            ld a, [bc]
            ld [hl], a
            inc bc
            ld a, 1
            ldh [rVBK], a
            ld a, [bc]
            or $87                          ; (priority, palette 7)
            ld [hl+], a
            xor a
            ldh [rVBK], a
            ei
            ret
; the trials' cursor (ShowPauseCursor) at the line pz_cr (bit 7: none shown)
pz_cur:     ld a, [gmode]
            and a
            ret z
            ld d, 0
.l:         ld a, [pz_cr]
            xor d
            ld e, 0
            jr nz, .n
            inc e
.n:         ld a, d                         ; (rows 1 and 3, column 4)
            and a
            ld l, $24
            jr z, .a
            ld l, $64
.a:         ldh a, [map_bk]
            ld h, a
            call pz_cel
            inc d
            bit 1, d
            jr z, .l
            ret
; a frame of the trials' menu (a step: two): carry when a choice's count is over
pz_men:     ld hl, pz_hf
            ld a, [hl]
            xor 1
            ld [hl], a
            jr nz, .k
            ld a, [pz_cd]                   ; the step's second frame: the fade's next step, below the box's lines
            and a
            ret z
            cp $10
            ret nc
.w:         ldh a, [rLY]
            ld hl, PZ_Y1
            cp [hl]
            jr c, .w
            cp 143
            jr nc, .w
            ld hl, fd_step
            ld a, [pz_cd]
            cp $0F
            jr z, .f
            xor a                           ; (one step darker each step)
            ldh [fd_t], a
.f:         ld a, 2
            call far_call
            xor a
            ret
.k:         ld a, [pz_cd]
            and a
            jr nz, .c
            call read_pad
            ldh a, [pad_new]
            ld b, a
            bit 4, b
            jr z, .m
            ld hl, $84                      ; (A: the choice)
            call snd_play
            ld a, $28
            ld [pz_cd], a
            and a
            ret
.m:         ld a, b                         ; (up / down: round)
            and $0C
            ret z
            ld hl, pz_cr
            ld a, [hl]
            xor 1
            ld [hl], a
            ld hl, $85
            call snd_play
            call pz_cur
            and a
            ret
.c:         ld hl, fd_vbl                   ; PModeDuel_Confirm (the V-Blank: the fade's palettes)
            ld a, [pz_cd]
            cp $0F
            jr nc, .c1
            ld a, 2
            call far_call
.c1:        ld hl, pz_cr
            ld a, [pz_cd]
            rra
            jr c, .c2
            set 7, [hl]
.c2:        call pz_cur
            ld hl, pz_cr
            res 7, [hl]
            ld hl, pz_cd
            ld a, [hl]
            dec a
            jr z, .e
            ld [hl], a
            and a
            ret
.e:         scf                             ; (pz_cd 1: a choice)
            ret
pz_sty:     db 7, 60, 64, 87                ; (the NGPC's timers at lines 65 and 57)
            dw pz_dat + 8
pz_dul:     db 10, 100, 56, 95
            dw pz_datd

; ---- the special stage's pause (ShowPause_Spc: its box on plane 1, which the NGPC does not show over the tube:
; the stage stops with its sound, the music goes on): ss.s ss_run after the step's wait
ss_pz:      call pz_pad
            ld a, b
            and a
            ret z
            ld a, [ss_st]
            cp SS_PLAY
            ret nz
            ld a, [ssp_f10]                 ; (PauseEnable_Off: byte_6910 bit 0 set with it)
            rra
            ret c
            ld a, [ss_pzen]
            and a
            ret z
            ld hl, $88                      ; PlaySound $88
            call snd_play
.lp:        ldh a, [vbl_cnt]                ; (a frame: the V-Blank's uploads and sound go on)
            ld b, a
            call wait_chg
            call pz_pad
            ld a, b
            and a
            jr z, .lp
            ldh a, [vbl_cnt]                ; (the step goes on now)
            ld [ss_vl], a
            ret

; stat_vec (11 of its 12 bytes): the line interrupt into WRAM 2
pzent:      push af
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            jp pz_isr
pzent_end:

; WRAM 2 PZ_RAM: only relative jumps inside. HUD_TOP and HUD_BOT as view.s stat_isr (the sound at HUD_TOP); the
; line before the box: the box's palette in its H-Blank; the box's last line: the window off and palette 7 back
pzram:
pzisr:      ldh a, [rLYC]
            cp HUD_TOP
            jr z, .top
            cp HUD_BOT
            jr z, .bot
            push bc
            push de
            push hl
            ld b, a
            ld a, [PZ_Y1]
            ld c, a
            cp b
            ldh a, [rLCDC]
            ld hl, PZ_BOX
            jr nz, .p
            res 5, a
            ld hl, PZ_PAL
            ld c, HUD_BOT
.p:         ld e, a
            ld a, c
            ldh [rLYC], a
            ld a, $80 | $38
            ldh [rBCPS], a
            ld c, low(rBCPD)
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld d, a
.w:         ldh a, [rSTAT]                  ; (the line's H-Blank)
            and 3
            jr nz, .w
            ld a, e
            ldh [rLCDC], a
            ld a, b
            ldh [c], a
            ld a, d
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
            pop hl
            pop de
            pop bc
            jp cd_xs
.top:       ldh a, [rLCDC]
            set 0, a
            ldh [rLCDC], a
            ld a, [PZ_Y0]
            dec a
            ldh [rLYC], a
            xor a                           ; (the sound's banks: 0-255; cur_rbh)
            ld [MBC5_BANKH], a
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            jp cd_xs
.bot:       ldh a, [rLCDC]
            res 0, a
            ldh [rLCDC], a
            jp cd_xs
pzram_end:

; work RAM $C000-$CFFF and banks 1-7 cleared, HRAM too (Lot Check: memory cleared at boot)
boot2:      ld hl, $C000                    ; (the stack: $C780-$C7FF, in use)
            ld bc, $0780
            call memclr
            ld hl, $C800
            ld bc, $0800
            call memclr
            ld a, 1
.b:         ldh [rSVBK], a
            push af
            ld hl, $D000
            ld bc, $1000
            call memclr
            pop af
            inc a
            cp 8
            jr nz, .b
            ld a, 1
            ldh [rSVBK], a
            ld hl, $FF80
            ld b, $7F
            xor a
.h:         ld [hl+], a
            dec b
            jr nz, .h
            ld a, CARDB
            ldh [hbank], a
            ld hl, snd_init                 ; (snd.s)
            ld a, SND_BANK
            call far_call
            ld hl, sav_boot                 ; (the save: the options, emeralds, puzzle parts; save.s)
            ld a, SAVEB
            call far_call
            xor a
            ldh [hbank], a
            ldh [rIF], a
            ld a, 1                         ; V-Blank only
            ldh [rIE], a
            ei
            jp title_far


; ---- the soft reset (main.s read_pad: A + B + Select + Start held; Lot Check): interrupts off, an H-Blank copy
; stopped, the display off in V-Blank, then the boot (start: the memory cleared, the sound, the options, the
; title). Entered with interrupts off and this bank mapped (ROM bank bit 8 clear)
soft_rst:   ld sp, $C800
            ldh a, [rHDMA5]                 ; (bit 7 clear: an H-Blank copy running)
            rlca
            jr c, .nd
            xor a
            ldh [rHDMA5], a
.nd:        xor a
            ldh [rIE], a
            ldh [rIF], a
            ldh [rSTAT], a
            ld [MBC5_RAMG], a               ; (cart RAM off)
            call lcd_off
            xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ldh [rWY], a
            ldh [rVBK], a
            ldh [rNR52], a                  ; (the sound off: snd_init starts it again)
            ld a, 1
            ldh [rSVBK], a
            ld a, $11                       ; (a Game Boy Color: we run on nothing else)
            jp start

pz_dat:     incbin_bytes PZ_DAT             ; the box's palette (8 bytes), its 7 tiles
pz_datd:    incbin_bytes PZ_DATD            ; the trials' box's 10 tiles, its map
pz_end:

section wram, $C1FC                 ; (after obj2.s's section at $C1EC)
pz_prv:     ds 1                            ; Start held at the last look
pz_cd:                                      ; Pause_Cntdown: the trials' choice's steps left (0: none made)
pz_req:     ds 1                            ; a press waiting for a map copy to end
