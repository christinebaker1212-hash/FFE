; ---- Sonic Pocket Adventure for Game Boy Color: the game's flow. A level is loaded with the LCD off
; (level_load), then runs one game step every second frame (30 a second, as the NGPC game: spa.asm
; WaitSomeFrames with FrameWaitCnt 2). Death (spa.asm CheckDeathPit, DoDeath, Death_Normal,
; sub_39C218): below Y 64 the player dies, jumps up and falls off the screen; then a life is lost and
; the level starts again (lives below 0: the game starts over).

section bank 0, $0800
game_start: xor a
            ld [cur_level], a
            ld a, 3                         ; lives (LifeCounter)
            ld [lives], a
            ld a, START_LEVEL
            ld [cur_level], a
            call puz_init
            ldh a, [rDIV]                   ; InitializeRNG (the clock's minutes / seconds there)
            ld h, a
            ldh a, [vbl_cnt]
            ld l, a
            call rng_seed
            ; (fall through)
; a level from its start (ResetLvlCntrs, sub_39E221: no star post)
level_new:  ld a, 1
            ld [lp_new], a
            ; (fall through)

; ---- the level cur_level, with the LCD off
level_load: call lcd_off
            ld a, 1                         ; V-Blank interrupt only while loading
            ldh [rIE], a
            xor a
            ldh [rSTAT], a
            ldh [rVBK], a
            ld hl, $C100                    ; work RAM of the level: view, player, collision, sprites
            ld bc, $0500
            call memclr
            ld hl, $C800                    ; the map mirror
            ld bc, $0800
            call memclr
            ld a, 3                         ; the tile queue
            ldh [rSVBK], a
            ld hl, $D000
            ld bc, $1000
            call memclr
            ld a, 1
            ldh [rSVBK], a
            ld a, 1                         ; the level's header bank (bank 1 table)
            ld [MBC5_BANKL], a
            ld a, [cur_level]
            ld l, a
            ld h, 0
            ld de, T_LEVELS
            add hl, de
            ld a, [hl]
            ld [lvl_bank], a
            ld [MBC5_BANKL], a
            ld a, [$4000]
            ld [lv_sx], a
            ld a, [$4001]
            ld [lv_sx + 1], a
            ld a, [$4002]
            ld [lv_sy], a
            ld a, [$4008]
            ld [mb_bank], a
            ld a, [$4009]
            ld [cl_bank], a
            ld a, [$400A]
            ld [lv_coll], a
            ld a, [$400C]
            ld [lv_h], a
            ld a, [$400D]
            ld [lv_h + 1], a
            ld a, [lp_new]                  ; a new level: the star post is its start
            and a
            jr z, .lp
            xor a
            ld [lp_new], a
            ld [lp_time], a
            ld [lp_time + 1], a
            ld [lp_p2], a
            dec a
            ld [lp_id], a
            ld a, [$400E]
            ld [lp_x], a
            ld a, [$400F]
            ld [lp_x + 1], a
            ld a, [$4050]
            ld [lp_y], a
            ld a, [$4051]
            ld [lp_y + 1], a
.lp:        ld a, [lp_x]                    ; (the player's start, for plr_init: the star post)
            ld [plr_start], a
            ld a, [lp_x + 1]
            ld [plr_start + 1], a
            ld a, [lp_y]
            ld [plr_start + 2], a
            ld a, [lp_y + 1]
            ld [plr_start + 3], a
            ld a, [lp_time]                 ; the time from the star post
            ld [lvl_time], a
            ld a, [lp_time + 1]
            ld [lvl_time + 1], a
            ld a, [lv_sx]                   ; width in pixels
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            ld [lv_w], a
            ld a, h
            ld [lv_w + 1], a
            xor a
            ld [death], a
            ld [g_fade], a
            ld [lvl_state], a
            call bg_pals
            call cells_init
            call ring_init
            call obj_level_init
            ld hl, hud_load                 ; the HUD (DoHUD_Main) as an object, as the original
            ld a, OBJB
            call obj_new
            ld a, 1
            ldh [rSVBK], a
            call oam_init
            call bank_plr
            call plr_init
            call cam_follow
            call bank0x
            call draw_all
            call flush_all                  ; (LCD off: everything at once)
            call set_scroll
            call spr_build
            call hram_dma
            call spr_upload
            ld a, 72                        ; the line interrupt for the attributes copy
            ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            xor a
            ldh [rIF], a
            ld a, 3
            ldh [rIE], a
            ld a, %10000111                 ; LCD on, BG + 8x16 sprites, tiles $8800 mode, map $9800
            ldh [rLCDC], a
            ldh a, [vbl_cnt]
            ldh [vbl_last], a

; ---- the game step
game_loop:  call wait_vbl
            call hd_pause
            call hram_dma                   ; the step's VRAM work, in the V-Blank
            call pal_vbl
            call spr_upload
            call fc_upload
            call flush
            call hd_resume
            call map_copy                   ; (after every general DMA: one would stop it)
            call set_scroll
            call read_pad
            call bank_plr
            call pad_ngp
            call plr_frame
            call bank0x
            ld hl, fc_tick
            inc [hl]
            call obj_tick
            call ring_coll
            call ring_anim
            call time_tick
            ld a, [lvl_state]               ; the act cleared (sub_39EA85: 4): the next level
            cp 4
            jr z, .clear
            call death_chk
            jr c, .next
            call scroll_cells
            call spr_build
            jr game_loop
.clear:     ld a, [cur_level]
            inc a
            cp N_LEVELS
            jr c, .cl
            xor a
.cl:        ld [cur_level], a
            jp level_new
.next:      ld a, [lives]                   ; a life lost: again, or from the start
            dec a
            ld [lives], a
            bit 7, a
            jp z, level_load
            jp game_start

; CheckTimeOver: the level's time (steps, at most 17999: 10 minutes)
time_tick:  ld a, [death]
            and a
            ret nz
            ld a, [lvl_state]               ; (stopped from the signpost on: byte_67D3 >= 2)
            cp 2
            ret nc
            ld hl, lvl_time
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, -17999
            add hl, de
            ret c
            ld hl, lvl_time
            inc [hl]
            ret nz
            inc hl
            inc [hl]
            ret

; CheckDeathPit: below Y 64 the player dies (DoDeath 1: Death_Normal); once dead, carry when the
; player has fallen off the screen (sub_39C218: screen Y >= $B8)
death_chk:  ld a, [death]
            and a
            jr nz, .dead
            ld a, [P_Y + 1]
            bit 7, a
            jr nz, .die
            and a
            ret nz
            ld a, [P_Y]
            cp 64
            ret nc
.die:       ld a, 1
            ld [death], a
            call bank_plr
            call p_death
            jp bank0x
.dead:      ld a, [lv_h]                    ; screen y = (height - 1 - Y) - cam_y
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            dec hl
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, h
            ret nz                          ; (above the screen)
            ld de, $B8 - 8                  ; (the NGPC screen is 8 lines taller)
            ld a, l
            sub e
            ld a, h
            sbc d
            ccf
            ret

; the player's bank mapped (hbank: the bank-0 services give it back)
bank_plr:   ld a, 1
            ldh [hbank], a
            ld [MBC5_BANKL], a
            ret
; no code bank (bank-0 code only: the services leave their data banks)
bank0x:     xor a
            ldh [hbank], a
            ret

game_end:

section wram, $C0B0
cur_level:  ds 1
lvl_bank:   ds 1
lives:      ds 1
death:      ds 1
g_fade:     ds 1
plr_start:  ds 4

section wram, $C0D0
lp_new:     ds 1                            ; star post (lampPost*): number ($FF none), parameter,
lp_id:      ds 1                            ;   position, time
lp_p2:      ds 1
lp_x:       ds 2
lp_y:       ds 2
lp_time:    ds 2
lvl_time:   ds 2                            ; LevelTime (steps)
lvl_state:  ds 1                            ; byte_67D3: 0 playing, 2 signpost, 3 results, 4 cleared
