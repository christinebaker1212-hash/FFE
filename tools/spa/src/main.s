; ---- Sonic Pocket Adventure for Game Boy Color: boot, interrupts, frame wait, joypad.
; Our own code (no game code); the game's data comes from the owner's ROM at build time.

#if T_PROF
section bank 0, $0000
; test builds (--prof): a step's marks (rst $00: build.py condp; game.s prof_end keeps them)
prof_mk:    ld a, [prof_i]
            cp 17
            ret nc
            inc a
            ld [prof_i], a
            dec a
            add a, a
            add a, low(prof_t)
            ld l, a
            ld h, high(prof_t)
            ldh a, [rLY]
            ld [hl+], a
            ldh a, [vbl_cnt]
            ld [hl], a
            ret
prof_go:    xor a
            ld [prof_i], a
            jr prof_mk
#endif
#if T_PROFO
prof_o0:    dec l                           ; (HL = base + 1)
            ld a, [hl+]
            ld [po_a], a
            ld a, [hl+]
            ld [po_a + 1], a
            ld a, [hl]
            ld [po_a + 2], a
            ldh a, [rLY]
            ld [po_t], a
            ret
#endif
#if T_SAMP
section bank 0, $0000                       ; (not with --prof: it uses $0000 too)
samp_vec:   push af                         ; (test builds: the sampler, bgc.s samp_isr in bank 2)
            ld a, 2
            ld [MBC5_BANKL], a
            xor a
            ld [MBC5_BANKH], a
            call samp_isr
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            ldh a, [cur_rb]
            ld [MBC5_BANKL], a
            pop af
            reti
#endif
#if T_SNAP
section bank 0, $0000
; (--snap builds) the player's step made ahead begun only at line $FF72, $FF73 x 4 cycles on (0: at once):
; test/jit.py stops it by the V-Blank at every place
snap_jit:   ldh a, [$FF72]
            ld b, a
.w:         ldh a, [rLY]
            cp b
            jr c, .w
            ldh a, [$FF73]
            inc a
.l:         dec a
            jr nz, .l
            ret
snap_ji2:   ldh a, [$FF74]                  ; (the same before the objects: $FF74 x 256 + $FF73 times 4 cycles)
            ld b, a
            ldh a, [$FF73]
            ld c, a
            inc b
            inc c
.d:         dec c
            jr nz, .d
            dec b
            jr nz, .d
            ret
#endif
#if T_TRAP
section bank 0, $0038                       ; (test builds: rst $38 = a jump into empty ROM: SP kept, stopped)
            di
            ld [$CFF0], sp
.h:         jr .h
#endif
section bank 0, $3FE0
; ---- the boss (boss.s, bow.s; bo_v bit 0: its map composited into the background): the step's
; overlay (BOW_BUILD, WRAM 7) and a map copy every step. The copy shows a V-Blank later (the flip, vbl_isr),
; with the step's own picture; the sprites that are parts of the boss (record +7F) stay where they were
; in the picture between (obj hd: o_hd)
bo_step:    ldh a, [bo_v]
            rra
            ret nc
            ld a, 7
            ldh [rSVBK], a
            call BOW_BUILD
            ld a, 1
            ldh [rSVBK], a
            ld [map_dirty], a
            ret
section bank 0, $0040
            jp vbl_vec                      ; (RAM: jp vbl_isr / jp stat_isr, or a screen's per-line
; the title card's line interrupt's way out (card.s cdisr runs in WRAM 2: the WRAM bank it found is
; mapped back from here, ROM)
cd_xs:      pop af
            ldh [rSVBK], a
            pop af
            reti
section bank 0, $0048                       ;   palette program: scr.s vec_init, hc_sw)
            jp stat_vec
section bank 0, $0050
#if T_SAMP
            jp samp_vec
#endif
section bank 0, $0063
; the boss's tiles made by the last step (bo_v bit 3) up, with room in this V-Blank (else with the flip)
bo_vblk:    push bc
            push de
            push hl
            ld b, BOSSB                     ; (boss.s bw_vbl)
            ld hl, BOW_VBL
bv_go:      ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            ldh a, [cur_rb]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld a, b
            ld [MBC5_BANKL], a
            call far_call.go                ; (jp hl)
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            ret
; (boss.s, here for room) a copy from ROM bank A, the caller's bank back
bo_bcopy:   ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call memcpy
            jp rbank
; hb_box (obj2.s) for boss code: the caller's bank back
bo_hbx:     call hb_box
            jp rbank
; the boss's row colours for the picture's scroll (an arena of several colours: bow.s bw_arm), in a V-Blank
; ---- 60 pictures a second from the game's 30 steps (the NGPC game steps every second frame: spa.asm
; WaitSomeFrames). A step's sprites are built twice: the OAM shadow (the step's picture) and OAMMID
; (WRAM 2: the picture between the step before and this one, each sprite moved back by half of what its
; object moved on screen, spr.s mid_seg). The step's first V-Blank shows the one between, with the scroll
; half way (pres_mid, pres_scr); the V-Blank in the middle of the next step shows the step itself (vbl_isr).
pres_mid:   call spr_held                   ; (no time left for Sonic's new tiles: the picture before stays,
            ret nz                          ;   the next V-Blank shows both; res.s)
            ld a, 2
            ldh [rSVBK], a
            ld a, high(OAMMID)
            call hram_dma + 2
            ld a, 1
            ldh [rSVBK], a
            ret
pres_scr:   ldh a, [bo_shk]
            ld b, a
            ld a, [pre_f]                   ; (the next step's player stage already made, game.s pre_run: the
            and a                           ;   picture's scroll as kept before it)
            call z, pres_snap
            ld hl, ps_sc
            ld a, [hl+]
            ldh [rSCX], a
            ld a, [hl+]
            add a, b
            ldh [rSCY], a
            ld a, [hl+]
            ldh [full_scx], a
            ld a, [hl]
            add a, b
            ldh [full_scy], a
            ld a, 1
            ldh [pres_f], a
            ret
; the finished step's scroll (the picture between, the step's own) -> ps_sc; B kept
pres_snap:  ld hl, ps_sc
            ld a, [mid_scx]
            ld [hl+], a
            ld a, [mid_scy]
            ld [hl+], a
            ld a, [cam_x]
            ld [hl+], a
            ld a, [cam_y]
            ld [hl], a
            ret
; A (a move on screen, signed) -> A its half, B the move; 32 or more either way (a jump): 0, 0
half8:      ld b, a
            add a, 32
            cp 64
            jr nc, .j
            ld a, b
            sra a
            ret
.j:         xor a
            ld b, a
            ret
; (oapi.s, here for room) the object's word at offset A -> HL (BC, DE kept)
og16:       ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
section bank 0, $0100
            nop
            jp start

section bank 0, $0150
; boot: A = $11 on a Game Boy Color; anything else gets the "Color only" screen (Lot Check)
start:      di
            ld sp, $C800
            cp $11
            jp nz, not_cgb
            ld a, [rKEY1]                   ; double speed
            bit 7, a
            jr nz, .ds
            ld a, 1
            ld [rKEY1], a
            xor a
            ldh [rIE], a
            ld a, $30
            ldh [rP1], a
            stop
.ds:        call lcd_off
            ld a, 1                         ; (far_call keeps the bank it found: HRAM is not set yet)
            ldh [hbank], a
            ld hl, boot2                    ; (pause.s, with the soft reset: the memory cleared, the title)
            ld a, CARDB
            jp far_call

; the LCD off, in V-Blank (Lot Check)
lcd_off:    ldh a, [rLCDC]
            bit 7, a
            ret z
.w:         ldh a, [rLY]
            cp 144
            jr c, .w
            ldh a, [rLCDC]
            res 7, a
            ldh [rLCDC], a
            ret

memclr:     push de                         ; (HL, BC bytes: 8 a pass; DE kept)
            ld e, c
            ld a, c
            and 7
            jr z, .b
            ld d, a
            xor a
.o:         ld [hl+], a
            dec d
            jr nz, .o
.b:         srl b
            rr e
            srl b
            rr e
            srl b
            rr e
            ld a, e
            or b
            jr z, .x
            ld a, e
            and a
            jr z, .s
            inc b
.s:         xor a
.l:         ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            dec e
            jr nz, .l
            dec b
            jr nz, .l
.x:         pop de
            ret
memcpy:     ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, memcpy
            ret

; ---- V-Blank: counted; the main loop does the frame's VRAM work right after its wait
vbl_isr:    push af
            xor a                           ; (banks 0-255 here: cur_rbh)
            ld [MBC5_BANKH], a
            ldh a, [vbl_cnt]
            inc a
            ldh [vbl_cnt], a
            ldh a, [bo_v]                   ; (with a boss or the title card, their V-Blank flips: boss.s bo_flip)
            and a
            jr z, .fl
            call bo_vblk
            jr .nf
.fl:        ldh a, [map_fl]                 ; the hidden BG map whole (view.s map_copy): shown
            and a
            jr z, .nf
            ldh a, [rHDMA5]
            bit 7, a
            jr z, .nf
            xor a
            ldh [map_fl], a
            ldh a, [map_bk]
            xor $98 ^ $9C
            ldh [map_bk], a
            ldh a, [rLCDC]
            xor 8
            ldh [rLCDC], a
.nf:
            ldh a, [bo_v]                   ; the HUD's top lines: sprites over the foreground
            swap a                          ;   (stat_isr: the BG's priority back at HUD_TOP), but with
            rra                             ;   Gigantic Angel (bit 4): its bombs come out from behind it there
            ldh a, [rLCDC]
            res 0, a
            jr nc, .hp
            inc a
.hp:
            ldh [rLCDC], a
            ld a, HUD_TOP
            call set_lyc
            xor a
            call hud_dry
            xor a                           ; (still banks 0-255)
            ld [MBC5_BANKH], a
            ldh a, [in_step]                ; the V-Blank in the middle of a step: tile uploads
            and a                           ;   (view.s flush; the staging ring is in WRAM: no ROM
            jr z, .x                        ;   bank needed; WRAM and VRAM banks kept). The first after in_step was
            cp 2                            ; (2: a late step's picture still to show: tails.s late_pres)
            jr z, .lt
            xor a                           ;   set: also when the step's own V-Blank work ran past one already
            ldh [in_step], a
            ldh a, [pres_f]                 ; the step's own picture (the one between showed a frame ago);
            and a                           ;   with a boss in the background only once its map is up
            jr z, .np
            xor a
            ldh [pres_f], a
            ldh a, [bo_v]
            rra
            jr nc, .pf
            ldh a, [map_fl]
            and a
            jr nz, .np
.pf:        call spr_lat                    ; (Sonic's tiles held back: now, or no new picture; res.s)
            call z, hram_dma
            ldh a, [full_scx]
            ldh [rSCX], a
            ldh a, [full_scy]
            ldh [rSCY], a
.np:        call rw_arm                     ; (the boss's rows' colours for this picture's scroll, before the
            push bc                         ;   uploads: only in lines 144-151)
            push de
            push hl
            ldh a, [rSVBK]
            push af
            ldh a, [rVBK]
            push af
            call fl_mid                     ; (it maps the step's bank back: cur_rb)
            ldh a, [rs_mc]                  ; (the act's results: their tiles and picture's map copy:
            and a                           ;   res.s rs_vbk)
            call nz, rs_vbk
            pop af
            ldh [rVBK], a
            pop af
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            jr .y
.x:         ldh a, [rs_mc]
            and a
            call nz, rs_late
            call rw_arm                     ; (the boss's rows' colours for this picture's scroll)
.y:         ld a, [co_st]                   ; (a coroutine running in the spare time, game.s: stopped at the
            dec a                           ;   step's V-Blank, co_susp; in the one in the middle of the step
            jr nz, vbl_tail                 ;   it runs on)
            push bc
            ldh a, [vbl_last]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            pop bc
            dec a
            jp nz, co_susp
            jr vbl_tail
.lt:        call late_v
            jr .y
vbl_tail:   ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop af
            reti
late_v:     push bc                         ; (a late step's V-Blank work: tails.s)
            push de
            push hl
            ld b, OBJ2B
            ld hl, late_pres
            jp bv_go

; wait for the game step: the NGPC game runs at 30 steps a second (spa.asm WaitSomeFrames with
; FrameWaitCnt 2), so a step starts at every second V-Blank. A step that ran past it: a lag
; frame, counted (lag_n), and the step starts at once.
WV_LN       = 4
wait_vbl:   call oq_idle                    ; (released lines' counts in the spare time)
            ldh a, [vbl_last]
            add a, 2
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            jr nz, .nz
            ldh a, [rLY]                    ; (its V-Blank only just over: the handler's own work ran to its end,
            cp WV_LN                        ;   as it does before a step that waits for it: on time)
            jr c, .go
            cp 144
            jr nc, .go
            ld a, 1
.nz:        bit 7, a
            jr nz, .w
            ldh a, [lv_dark]                ; (late: the next V-Blank, for the V-Blank work; counted,
            and a                           ;   but not behind a level's black start)
            jr nz, .dk
            ldh a, [lag_n]
            inc a
            ldh [lag_n], a
.dk:        ldh a, [vbl_cnt]
            inc a
            ld b, a
.w:         ldh a, [rs_mc]                  ; (the act's results: the next picture in the spare time, res.s rs_gl)
            and a
            call nz, rs_glk
            ldh a, [rHDMA5]                 ; (an H-Blank DMA does not run while halted)
            bit 7, a
            jr z, .b
            ld a, [tq_n]                    ; (the free lines: queued tiles in the H-Blanks)
            and a
            jr z, .h
            ldh a, [rLY]
            cp 141
            jr nc, .h
            push bc
            call idle_up
            pop bc
            jr .b
.h:         di                              ; (as wait_chg)
            ldh a, [vbl_cnt]
            cp b
            jr z, .hx
            halt
            nop
.hx:        ei
.b:         ldh a, [vbl_cnt]
            cp b
            jr nz, .w
.go:        ld a, b
            ldh [vbl_last], a
            ret
; until the V-Blanks' count is no longer B (the count tested with the interrupts off: a V-Blank between the test and
; the halt would be slept through; a halt with them off still wakes) -> A the count
wait_chg:   di
            ldh a, [vbl_cnt]
            cp b
            jr nz, .x
            halt
            nop
            ei
            jr wait_chg
.x:         reti
; wait for the next V-Blank only (loads, screens outside the game step)
wait_one:   ldh a, [vbl_cnt]
            ld b, a
            call wait_chg
            ldh [vbl_last], a
            ret

; the joypad -> pad (held: bit 0 right, 1 left, 2 up, 3 down, 4 A, 5 B, 6 Select, 7 Start), pad_new
read_pad:   ld a, $20
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            ld b, a
            ld a, $10
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            swap a
            or b
            ld b, a
            ld a, $30
            ldh [rP1], a
            ldh a, [pad]
            cpl
            and b
            ldh [pad_new], a
            ld a, b
            ldh [pad], a
#if T_SNAP
            push hl                         ; (--snap builds: no soft reset, for the room; the reads counted, for the test
            ld hl, $C780                    ;   that feeds the keys: the stack's lowest byte)
            inc [hl]
            pop hl
            ret
#else
            or $0F                          ; A + B + Select + Start: the soft reset (pause.s soft_rst; Lot Check)
            inc a
            ret nz
            di
            ld [MBC5_BANKH], a
            ld a, CARDB
            ld [MBC5_BANKL], a
            jp soft_rst
#endif

; ---- not a Game Boy Color: the message (bank 2, with the font it uses)
not_cgb:    ld a, 2
            ld [MBC5_BANKL], a
            jp ncg_b2
main_end:

section hram, $FF80
vbl_cnt:    ds 1
pad:        ds 1
pad_new:    ds 1
vbl_last:   ds 1
lag_n:      ds 1
in_step:    ds 1
cur_rb:     ds 1                            ; (the ROM bank mapped: interrupts restore it)
map_fl:     ds 1                            ; 1: the hidden BG map whole once the H-Blank copy ends
map_bk:     ds 1                            ; the hidden BG map's address high ($98 / $9C; view.s)
bo_v:       ds 1                            ; the boss (boss.s): bit 0 its map shown, bit 1 palettes due, bit 3 tiles due
bo_flp:     ds 1                            ; (a map flip in this V-Blank)
pres_f:     ds 1                            ; (the step's own picture due in the next V-Blank: vbl_isr)

section hram, $FFB7
fstep:      ds 1                            ; the step's stamp (1-255) and the one before (obj hd: +7A)
fprev:      ds 1
m_hy:       ds 1                            ; spr.s mid_seg: the segment's half move, its ends
m_hx:       ds 1
m_st:       ds 1
m_end:      ds 1
full_scx:   ds 1                            ; (the step's scroll, held for vbl_isr)
full_scy:   ds 1
cur_rbh:    ds 1                            ; the ROM bank's bit 8 as mapped (bow.s: the boss's data; interrupts
                                            ;   work with banks 0-255 and put it back)

section wram, $C148
pcam_x:     ds 1                            ; plr.s pres_cam: the camera a step ago (low bytes),
pcam_y:     ds 1
hs_x:       ds 1                            ;   half the move of what stands still in the level,
hs_y:       ds 1
mid_scx:    ds 1                            ;   the scroll of the picture between
mid_scy:    ds 1
ha_x:       ds 1                            ;   and what a part of the boss in the background adds (o_hd)
ha_y:       ds 1
p_psx:      ds 2                            ; (Sonic's screen position a step ago, low bytes: x, y)
so_mid:     ds 1                            ; (spr_q: the requests' picture between too)
hud_md:     ds 1                            ; (the HUD's entries changed: copied to OAMMID)
pre_f:      ds 1                            ; (game.s pre_run: the next step's player stage is made)
ps_sc:      ds 4                            ; (the finished step's scroll: mid x, y, full x, y)

section bank 2, $4000
; ---- not a Game Boy Color: the message (the game's own font from the ROM, this bank's $7000)
ncg_b2:     ld sp, $C800
            call lcd_off
            ld a, 2
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld hl, $7000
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
            ld hl, ncg_txt
            ld de, $9800 + 32 * 7 + 1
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
.d:         ld a, %11010011                 ; (white letters with their black edge, on black)
            ldh [rBGP], a
            ld a, $91
            ldh [rLCDC], a
.s:         halt
            jr .s
ncg_txt:    db "This Game Pak only", 1, "works on the", 1, "Game Boy Color.", 0
b2_end:
