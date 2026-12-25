section bank CARDB, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: the zone title card at a level's start (and after a life
; lost), written from what the original does (game.c Game_LoadLvl .. Game_StartPlay; title_cards.c
; ShowTitleCard / TitleCard_* / TCardAct_*). The NGPC shows the card's letters on scroll plane 1 over the
; level's plane 2 (plane 1 is drawn at Game_StartPlay); the Game Boy Color's one background gets, at build
; time (card.py), the picture of every place the name stops at, drawn into the cells it crosses:
; - the level is drawn with the cells' plane-2 variants on the screen (cd_setup: card.py's grid);
; - a spare palette P is rewritten in H-Blank along the band rows (the line interrupt in WRAM 2, cd_isr);
; - the TitleCard object's front camera picks the picture: its cells go into the map mirror with pool
;   slots $180 + i (VRAM bank 1 $8800), their tiles by one general DMA in the V-Blank that flips the map
;   copy holding them (cd_vbl), so map and tiles change together;
; - the level fades in from white (FadeInLevelPal: card.py's 16 states of the palettes and the bands).
; Data: card.py pack (the level header's $4054: the card's first bank, 256 + it).

; (obj.s obj_load with lv_oidx = this bank while the card shows: an object index of one empty screen)
            db 1, 1, 0, 0

; WRAM 2 (the card's; SLOT_REF ends at $D5FF, OAMMID starts at $DE00)
CD_EVI     = $D600                 ; the line interrupt's next event
CD_LIVE    = $D601                 ; the band colours shown: CD_BUFA or CD_BUFB (low byte)
CD_PP      = $D602                 ; $80 + 8 P (BCPS)
CD_FIRST   = $D603                 ; the first event's line
CD_NEXT    = $D604                 ; a picture's tiles to come: count (0 none), bank, address (with the map
CD_ARM     = $D608                 ;   copy that holds it: armed, done when it shows)
CD_PV      = $D60C                 ; the staged palettes due (the next V-Blank)
CD_OFF     = $D60D                 ; the card's interrupts to go (the next V-Blank)
CD_CUR     = $D60E                 ; the picture on the map ($FF none)
CD_N       = $D60F                 ; its cells
CD_EV      = $D610                 ; events: (the next line, the band's colours in the buffer / $FF the
                                   ;   attributes' copy) x up to 10
CD_BASE    = $D624                 ; the card's first bank (low byte; bit 8 set)
CD_RB      = $D625                 ; the place record's bank, address
CD_RA      = $D626
CD_OIDX    = $D628                 ; the level's object index bank (obj.s lv_oidx)
CD_T       = $D629                 ; the fade state (0 white .. 15)
CD_PREV    = $D62A                 ; the front camera the step before
CD_BL      = $D62F                 ; the bands not written yet (the load behind black: until the first palettes)
CD_TMP     = $D630                 ; (8 bytes)
CD_TC      = $D638                 ; (cd_events / cd_pic scratch)
CD_TA      = $D639
CD_TR      = $D63A
CD_BUFA    = $D640                 ; the band colours (8 bytes an event), two sets
CD_BUFB    = $D680
CD_PALS    = $D6C0                 ; the staged palettes: background 64, Sonic's sprites 32
CD_REC     = $D720                 ; the place record's first 82 bytes (card.py pack)
CD_ROWM    = $D780                 ; the screen rows with plane-2 variants (19)
CD_ROW     = $D7A0                 ; a grid row (21 words)
CD_RAM     = $D800                 ; the RAM code (cram)
CD_OFS     = $DA00                 ; the picture's cells: map mirror offsets (2 bytes each)
CD_SAVE    = $DB00                 ;   the mirror's tile and attribute they replaced
CD_LIST    = $DC00                 ;   their (row, column) from the record
CD_DIR     = $DD00                 ; the card's directory (64 bytes)
CD_TMP2    = $DD40                 ; (cd_rot: Sonic's OAM entries, up to 26)

; record offsets
R_CAM      = 0
R_P        = 4
R_NEV      = 5
R_PICS     = 16
R_GRID     = 82
R_BC       = 880

cd_rcopy   = CD_RAM + rcopy - cram
cd_vblr    = CD_RAM + cdv - cram
cd_isr     = CD_RAM + cdisr - cram

; the front camera's pictures shown: the name's x ((32 - camera) & 255) in each (card.py NAME_X)
nx_tab:     db 140, 120, 100, 80, 60, 40, 32, 54, 76, 98, 120

; ---- level_load (game.s), in place of draw_all: the card's set-up, or the level as before when none
cd_setup:   ld a, [sc_scn]                  ; (the scene before Sky Chase: sc_setup)
            and a
            jp nz, sc_setup
            xor a
            ld [cd_on], a
            ld [b6714], a
            ld a, 2
            ldh [rSVBK], a
            ld hl, cram                     ; the RAM code
            ld de, CD_RAM
            ld bc, cram_end - cram
            call memcpy
            ld a, [lvl_bank]                ; the header's object index bank, the card's first bank
            ld hl, $4052
            ld de, CD_TMP
            ld bc, 4
            call bo_bcopy
            ld a, [CD_TMP]
            ld [CD_OIDX], a
            ld a, [CD_TMP + 2]              ; (bank 256 + this: any, 0 too)
            ld [CD_BASE], a
            ld hl, $4000                    ; the directory: the place of the start / star post lp_id
            ld de, CD_DIR
            ld bc, 64
            call cd_rcopy
            ld a, [CD_DIR]
            and a
            jp z, cd_none
            ld b, a
            ld hl, CD_DIR + 2
            ld a, [lp_id]
            ld c, a
.f:         ld a, [hl]
            cp c
            jr z, .got
            inc hl
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .f
            jp cd_none
.got:       inc hl
            ld a, [CD_BASE]
            add a, [hl]
            ld [CD_RB], a
            inc hl
            ld a, [hl+]
            ld [CD_RA], a
            ld e, a
            ld a, [hl]
            ld [CD_RA + 1], a
            ld h, a
            ld l, e
            ld de, CD_REC
            ld bc, R_GRID
            ld a, [CD_RB]
            call cd_rcopy
            ld hl, CD_REC + R_CAM           ; the camera at the card's (Game_StartCam)
            ld de, cam_x
            ld bc, 4
            call memcpy
            ld a, 2
            ldh [rSVBK], a
            call ngp_cam                    ; (the objects' two cameras: obj.s)
            call ngp_cam
            ld a, 2
            ldh [rSVBK], a
            ld hl, SLOT_REF + $180          ; the pool's slots kept out of the cache
            ld b, $80
.pk:        ld [hl], $FF
            inc hl
            dec b
            jr nz, .pk
            call cd_events
            xor a                           ; fade state 0: white
            ld [CD_T], a
            call cd_stage
            ld a, [CD_LIVE]                 ; (both sets alike: the staged one into the live one)
            ld e, a
            ld d, high(CD_BUFA)
            xor low(CD_BUFA) ^ low(CD_BUFB)
            ld l, a
            ld h, d
            ld bc, 64
            call memcpy
            xor a
            ld [CD_EVI], a
            ld [CD_NEXT], a
            ld [CD_ARM], a
            ld [CD_OFF], a
            ld [CD_N], a
            dec a
            ld [CD_CUR], a
            ld a, $80
            ld [CD_PREV], a
            xor a                           ; (black while the level loads: gc_run shows the card white)
            ld [CD_PV], a
            inc a
            ld [CD_BL], a
            ld a, [cur_level]               ; the level with the plane-2 variants on the screen (Chaotic Space: its
            cp 13 - LVL_BASE                ;   space, chaos.s)
            ld hl, cs_draw
            ld a, CHAOSB
            push af
            call z, far_call
            pop af
            call nz, cd_draw
            xor a                           ; (the act's results' mid-step map copies off: res.s)
            ldh [rs_mc], a
            ld hl, stat_ent                 ; the line interrupt's entry (stat_vec: 11 of its 12 bytes)
            ld de, stat_vec
            ld bc, stat_ent_end - stat_ent
            call memcpy
            ld a, 2
            ldh [rSVBK], a
            ld hl, BOW + 7                  ; (bow_ent's jump after it maps WRAM 2 is fetched from WRAM 2: the
            ld a, $C3                       ;   same jump there, in the pool's SLOT_CELL entries, unused while
            ld [hl+], a                     ;   the card holds the pool)
            ld a, low(cd_vblr)
            ld [hl+], a
            ld [hl], high(cd_vblr)
            ld a, 7                         ; the V-Blank's (main.s vbl_isr -> bo_vblk -> BOW_VBL)
            ldh [rSVBK], a
            ld hl, bow_ent
            ld de, BOW
            ld bc, bow_ent_end - bow_ent
            call memcpy
            ld a, $80
            ldh [bo_v], a
            ld a, 1
            ldh [rSVBK], a
            ld [cd_on], a
            ld hl, P_STATE                  ; the player held, out of sight, until the card lets him
            ld a, low(p_card)
            ld [hl+], a
            ld [hl], high(p_card)
            ld a, [P_Y + 1]
            add a, $40
            ld [P_Y + 1], a
            ld a, CARDB                     ; no level objects yet (the empty index above)
            ld [lv_oidx], a
            ld a, 2                         ; (the time stands: game.s time_tick)
            ld [lvl_state], a
            xor a
            ldh [lv_dark], a
            ld hl, $7F                      ; (Game_LoadLvl: the sound stopped)
            call snd_play
            ld hl, gc_run                   ; the level's own steps (the game object's states)
            ld a, CARDB
            call obj_new
            ld a, 1
            ldh [rSVBK], a
            ret
; no card: the level as before
cd_none:    ld a, 1
            ldh [rSVBK], a
            ld hl, draw_all
            call b0_call
            ld a, 6
            ldh [lv_dark], a
            ld hl, hud_load
            ld a, OBJB
            call obj_new
            call cd_6714
            ld a, 1
            ldh [rSVBK], a
            jp lvl_bgm
; ---- the scene before Sky Chase (knux.s sc_main; boss_knuckles.c Boss3_ToSC: InitLevel, DrawLvlPlane2 at the camera X
; $40, NGPC Y $80, FadeInLevelPal from black; the sounds $7F, $B3): the level drawn behind the black (bgc.s lv_white
; kept the display on), no card, no HUD, no objects (the card's empty index), the player held out of sight; the fade's
; full colours (bgc.s FD_ORG: the level's BG palettes, Sonic's sprites) and black now, the scene's object
sc_setup:   ld a, 1
            ldh [rSVBK], a
            xor a
            ld [cd_on], a
            ld [b6714], a
            ldh [bo_v], a
            ldh [bo_shk], a
            ldh [lv_dark], a
            ldh [rs_mc], a
            ld a, $40
            ld [cam_x], a
            xor a
            ld [cam_x + 1], a
            ld a, [lv_h]
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            ld de, -(152 + $80)
            add hl, de
            ld a, l
            ld [cam_y], a
            ld a, h
            ld [cam_y + 1], a
            call ngp_cam
            call ngp_cam
            ld hl, draw_all
            call b0_call
            ld a, CARDB
            ld [lv_oidx], a
            ld a, 2                         ; (the time stands, no pause)
            ld [lvl_state], a
            ld hl, P_STATE
            ld a, low(p_card)
            ld [hl+], a
            ld [hl], high(p_card)
            ld a, [P_Y + 1]
            add a, $40
            ld [P_Y + 1], a
            ld a, 6
            ldh [rSVBK], a
            ld a, [lvl_bank]
            ld hl, $4010
            ld de, FD_ORG
            ld bc, 64
            call bo_bcopy
            ld a, OBJB
            ld hl, son_pals
            ld de, FD_ORG + 64
            ld bc, 32
            call bo_bcopy
            ld a, 1
            ldh [rSVBK], a
            ld b, 15
            ld d, 0
            ld hl, cf_lvl
            ld a, 2
            call far_call
            ld hl, $7F
            call snd_play
            ld hl, $B3
            call snd_play
            ld hl, sc_main
            ld a, OBJ2B
            call obj_new
            ld a, 1
            ldh [rSVBK], a
            ret
; PlayLevelBGM (here: the fixed bank is full; game.s restore_bgm far-calls it): the level's sound group and music (the NGPC: NSI 1 .. GA 2 groups $10-$1B with
; songs $32-$3D, Last Utopia $1E / $40, Chaotic Space $1D / $3F)
lvl_bgm:    ld a, [cur_level]
            add a, LVL_BASE
            ld b, $1E
            ld c, $40
            cp 12
            jr z, .g
            ld b, $1D
            ld c, $3F
            cp 13
            jr z, .g
            ld c, a
            add a, $10
            ld b, a
            ld a, c
            add a, $32
            ld c, a
.g:         ld a, b
            call snd_group
            ld l, c
            ld h, 0
            jp snd_play
; byte_6714 (Game_StartPlay): the HUD shown and the player kept on the screen (plr.s plr_lock), but in Sky Chase
; and Last Utopia (there Tails's plane, TlsPln_FlyIn, and the Knuckles fight, Knux_LockCam, set it)
cd_6714:    ld a, [cur_level]
            add a, LVL_BASE
            cp 8
            jr z, .n
            cp 12
            jr nc, .n
            ld a, 1
            jr .s
.n:         xor a
.s:         ld [b6714], a
            ret

; the line interrupt's events from the record: band event i at its line - 1 (the colours written in that
; line's H-Blank), the attributes' copy at line 72 (or the first line after it no band event takes)
cd_events:  ld a, [CD_REC + R_P]
            add a, a
            add a, a
            add a, a
            or $80
            ld [CD_PP], a
            ld a, low(CD_BUFA)
            ld [CD_LIVE], a
            ld c, 72                        ; C = the attributes' line
.al:        ld hl, CD_REC + 8
            ld a, [CD_REC + R_NEV]
            ld b, a
.ac:        ld a, [hl+]
            dec a
            cp c
            jr z, .an
            dec b
            jr nz, .ac
            jr .ad
.an:        inc c
            jr .al
.ad:        ld hl, CD_EV                    ; the events in line order: merge the attributes' in
            ld de, CD_REC + 8
            ld a, [CD_REC + R_NEV]
            ld b, a
            ld a, 0                         ; (A' = the band's colours: 8 i)
            ld [CD_TC], a
            ld a, 1
            ld [CD_TA], a                  ; (the attributes' still to place)
.m:         ld a, b
            and a
            jr z, .last
            ld a, [de]
            dec a                           ; the band event's line
            push af
            ld a, [CD_TA]
            and a
            jr z, .band
            pop af
            push af
            cp c
            jr c, .band
            pop af                          ; the attributes' first
            xor a
            ld [CD_TA], a
            ld a, c
            call .put
            ld [hl], $FF
            inc hl
            jr .m
.band:      pop af
            call .put
            ld a, [CD_TC]
            ld [hl+], a
            add a, 8
            ld [CD_TC], a
            inc de
            dec b
            jr .m
.last:      ld a, [CD_TA]
            and a
            jr z, .end
            ld a, c
            call .put
            ld [hl], $FF
            inc hl
.end:       ld a, HUD_BOT                   ; (the last event's next: the HUD's bottom)
            jr .put
; (an event at line A: the event before gets it as its next line, the first is CD_FIRST; HL: the new
; event's place -> its colours' byte)
.put:       push af
            ld a, l
            cp low(CD_EV)
            jr nz, .pp
            pop af
            ld [CD_FIRST], a
            jr .pq
.pp:        dec hl
            dec hl
            pop af
            ld [hl+], a
            inc hl
.pq:        inc hl
            ret

; ---- the level drawn at the camera (view.s draw_all), each screen row's cells with plane-1 pixels swapped
; for their plane-2 variants (the record's grid); the rows with any kept in CD_ROWM
cd_draw:    call cam_cells
            ld hl, cx
            ld de, dc0
            ld bc, 4
            call memcpy                     ; (dc0, dr0 = cx, cy)
            ld a, RH
            ld [vk], a
            ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
.r:         ld c, 1                         ; (as put_rowr)
            ld hl, oq_conf
            call b0_call
            ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld hl, fetch_row
            call b0_call
            call cd_subrow
            ld a, 1                         ; (line_put: WRAM 1 mapped)
            ldh [rSVBK], a
            ld b, RW
            ld hl, line_put
            call b0_call
            ld hl, fl_rows
            call b0_call
            ld hl, vy
            call inc16
            ld hl, vk
            dec [hl]
            jr nz, .r
            ret
; the row vy's screen columns from the grid (screen row vy - dr0 - RM, 0-18)
cd_subrow:  ld a, 2                         ; (the card's variables: WRAM 2)
            ldh [rSVBK], a
            ld a, [dr0]
            ld c, a
            ld a, [vy]
            sub c
            sub RM
            cp 19
            ret nc
            ld hl, 0                        ; the grid row: + 42 row
            ld de, 42
            and a
            jr z, .z
.m:         add hl, de
            dec a
            jr nz, .m
.z:
            ld a, [CD_RA]
            add a, low(R_GRID)
            ld e, a
            ld a, [CD_RA + 1]
            adc a, high(R_GRID)
            ld d, a
            add hl, de
            ld de, CD_ROW
            ld bc, 42
            ld a, [CD_RB]
            call cd_rcopy
            ld b, 0                         ; B = any variant in the row
            ld hl, CD_ROW
            ld de, IDBUF + 2 * RM
            ld c, 21
.c:         ld a, [hl+]
            and [hl]
            inc a
            jr z, .n
            dec hl
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            dec de
            ld b, 1
            jr .nx
.n:         inc hl
.nx:        inc de
            inc de
            dec c
            jr nz, .c
            ld a, [dr0]
            ld c, a
            ld a, [vy]
            sub c
            sub RM
            ld l, a
            ld h, 0
            ld de, CD_ROWM
            add hl, de
            ld [hl], b
            ld a, 1
            ldh [rSVBK], a
            ret

; the staged palettes and band colours of fade state CD_T (WRAM 2 mapped)
cd_stage:   xor a
            ld [CD_PV], a
            ld a, [CD_T]                    ; background: $4300 + $400 x the place's set + 64 t
            swap a                          ; (t < 16)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, [CD_REC + 7]
            add a, a
            add a, a
            add a, $43
            add a, h
            ld h, a
            ld de, CD_PALS
            ld bc, 64
            ld a, [CD_BASE]
            call cd_rcopy
            ld a, [CD_T]                    ; Sonic's: $4100 + 32 t
            swap a
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $4100
            add hl, de
            ld de, CD_PALS + 64
            ld bc, 32
            ld a, [CD_BASE]
            call cd_rcopy
            ld a, [CD_REC + R_NEV]          ; the bands: record + 880 + 8 nev t, into the set not shown
            add a, a
            add a, a
            add a, a
            ld c, a
            ld b, 0
            ld a, [CD_T]
            ld hl, R_BC
            and a
            jr z, .b0
.bm:        add hl, bc
            dec a
            jr nz, .bm
.b0:        ld a, [CD_RA]
            add a, l
            ld l, a
            ld a, [CD_RA + 1]
            adc a, h
            ld h, a
            ld a, [CD_LIVE]
            xor low(CD_BUFA) ^ low(CD_BUFB)
            ld e, a
            ld d, high(CD_BUFA)
            ld a, [CD_RB]
            call cd_rcopy
            ld a, 1
            ld [CD_PV], a
            ret

; ---- the picture A ($FF none) on the map mirror (from an object: WRAM 4 back at the end)
cd_pic:     ld c, a
            ld a, 2
            ldh [rSVBK], a
            ld a, [CD_CUR]
            cp c
            jr z, .x
            ld a, c
            ld [CD_CUR], a
.w:         ld a, [map_dirty]               ; (a copy of the mirror under way: its end first)
            and a
            jr nz, .go
            ld a, [hd_attr]
            and a
            jr nz, .w
            ldh a, [rHDMA5]
            bit 7, a
            jr z, .w
.go:        di                              ; (the copy done carried a picture whose tiles the V-Blank has not
            ld a, [map_dirty]               ;   armed yet: armed now, before NEXT is the new one's)
            and a
            jr nz, .na
            ld a, [CD_NEXT]
            and a
            jr z, .na
            ld hl, CD_NEXT
            ld de, CD_ARM
            ld b, 4
.ar:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .ar
            xor a
            ld [CD_NEXT], a
.na:        ei
            ld a, [CD_N]                    ; the cells before back
            and a
            jr z, .new
            ld b, a
            ld hl, CD_OFS
            ld de, CD_SAVE
.r:         push bc
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            push hl
            ld hl, MAPT
            add hl, bc
            ld a, [de]
            inc de
            ld [hl], a
            set 2, h
            ld a, [de]
            inc de
            ld [hl], a
            pop hl
            pop bc
            dec b
            jr nz, .r
            xor a
            ld [CD_N], a
.new:       ld a, [CD_CUR]
            inc a
            jr z, .done
            dec a                           ; its record entry: + 16 + 6 picture
            ld c, a
            add a, a
            add a, c
            add a, a
            add a, low(CD_REC + R_PICS)
            ld l, a
            ld h, high(CD_REC + R_PICS)
            ld a, [hl+]                     ; tiles: bank, address, count
            ld b, a
            ld a, [CD_BASE]
            add a, b
            ld [CD_TMP], a
            ld a, [hl+]
            ld [CD_TMP + 1], a
            ld a, [hl+]
            ld [CD_TMP + 2], a
            ld a, [hl+]
            ld [CD_N], a
            ld [CD_TMP + 3], a
            ld a, [hl+]                     ; the cells (row, column bytes)
            ld h, [hl]
            ld l, a
            ld a, [CD_N]
            add a, a
            ld c, a
            ld b, 0
            ld de, CD_LIST
            ld a, [CD_RB]
            call cd_rcopy
            ld a, [CD_REC + R_CAM + 2]      ; the camera's cell: r0 = cam_y / 8, c0 = cam_x / 8
            ld l, a
            ld a, [CD_REC + R_CAM + 3]
            ld h, a
            call cd_div8
            ld [CD_TR], a
            ld a, [CD_REC + R_CAM]
            ld l, a
            ld a, [CD_REC + R_CAM + 1]
            ld h, a
            call cd_div8
            ld [CD_TC], a
            ld a, [CD_PP]                   ; the attribute: P, VRAM bank 1
            rrca
            rrca
            rrca
            and 7
            or 8
            ld [CD_TA], a
            ld a, [CD_N]
            ld b, a
            ld hl, CD_LIST
            ld de, CD_OFS
.c:         push bc
            ld a, [hl]                      ; (row bit 7: the background in front of the sprites: Sonic behind
            and $80                         ;   the letters, card.py)
            ld [CD_TMP + 4], a
            ld a, [CD_TR]                   ; offset = ((r0 + r) & 31) * 32 + ((c0 + c) & 31)
            add a, [hl]
            inc hl
            and 31
            ld b, a
            ld a, [CD_TC]
            add a, [hl]
            inc hl
            and 31
            ld c, a
            push hl
            ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            or c
            ld l, a
            ld [de], a
            inc e
            ld a, h
            ld [de], a
            inc e
            ld bc, MAPT
            add hl, bc
            push de
            dec e                           ; (its saved pair: the same place in CD_SAVE)
            dec e
            inc d
            ld a, [hl]
            ld [de], a
            inc e
            ld a, e                         ; the pool's tile: $80 + the cell's number
            srl a
            or $80
            ld [hl], a
            set 2, h
            ld a, [hl]
            ld [de], a
            ld a, [CD_TMP + 4]
            ld c, a
            ld a, [CD_TA]
            or c
            ld [hl], a
            pop de
            pop hl
            pop bc
            dec b
            jr nz, .c
            ld a, 1                         ; the map, then the tiles with it (cd_vbl)
            ld [map_dirty], a
            ld hl, CD_TMP                   ; (NEXT: count last, then bank, address)
            ld de, CD_NEXT + 1
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            ld a, [CD_N]
            ld [CD_NEXT], a
            jr .x
.done:      ld a, 1
            ld [map_dirty], a
.x:         ld a, 4
            ldh [rSVBK], a
            ret
cd_div8:    srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, l
            ret

; ---- Game_* (the level's game object while the card shows): the title card, its signals, the fade, the play
gc_run:     ld a, 2                         ; (the fade's state again: the load's last LCDC write took the
            ldh [rSVBK], a                  ;   sprites off after the V-Blank put them on)
            ld a, 1
            ld [CD_PV], a
            ld a, 4
            ldh [rSVBK], a
            ld e, 0
            ld a, $0C
            call os8
            ld e, $19                       ; (Game_DelayBGM: the level's music after 25 steps)
            ld a, $39
            call os8
            ld hl, tc_show                  ; ShowTitleCard
            ld a, CARDB
            call obj_new
            ld hl, gc_wait1
            ld a, CARDB
            jp obj_setprg
gc_bgm:     ld a, $39
            call og8
            and a
            ret z
            dec a
            ld [hl], a
            ret nz
            jp lvl_bgm
; Game_InitObjs: when the card says so, the level's objects, the player, the fade
gc_wait1:   call gc_bgm
            ld a, $0C
            call og8
            cp 1
            ret nz
            ld a, 2                         ; (ClrLvlTimer: word_6930 still 0, bgc.s lv_clr)
            ldh [rSVBK], a
            ld a, [CD_OIDX]                 ; the objects' loader
            ld [lv_oidx], a
            ld a, 4
            ldh [rSVBK], a
            ld a, [P_Y + 1]                 ; the player shown and running (as the original's from here: the
            sub $40                         ;   camera held until the card ends, plr.s cam_follow)
            ld [P_Y + 1], a
            ld hl, P_STATE
            ld a, low(p_stop)
            ld [hl+], a
            ld [hl], high(p_stop)
            ld a, [cur_level]               ; (Sky Chase: waiting for the plane, plr.s p_scwt0)
            add a, LVL_BASE
            cp 8
            jr nz, .nw
            ld hl, P_STATE
            ld a, low(p_scwt0)
            ld [hl+], a
            ld [hl], high(p_scwt0)
.nw:        ld a, [cur_level]               ; Last Utopia: Plr_LUWaitStart (utopia.s k6l_wait); Gigantic Angel 2
            add a, LVL_BASE                 ;   from its start: Plr_GA2Wait (k6g_plr); he waits at X $20
            ld b, 20
            cp 12
            jr z, .sc
            cp 11
            jr nz, .nu
            ld a, [lp_id]
            inc a
            ld a, 11
            jr nz, .nu
            push bc
            ld hl, k6g_flr
            ld a, OBJ4B
            call obj_new
            pop bc
            ld b, K6P_GA
.sc:        ld a, $20
            ld [P_X], a
            ld hl, P_STATE
            ld a, low(p_far)
            ld [hl+], a
            ld [hl], high(p_far)
            ld a, b
            ld [P_3C], a
            ld a, [cur_level]
            add a, LVL_BASE
.nu:        cp 13                           ; (Chaotic Space: chaos.s)
            ld hl, cs_load
            ld a, CHAOSB
            call z, far_call
            ld hl, hud_load                 ; the HUD (as the original's: made here, hidden until the play; its
            ld a, OBJB                      ;   frames loaded meanwhile)
            call obj_new
            ld a, [cur_level]               ; Sky Chase: Tails's plane (tails.s)
            add a, LVL_BASE
            cp 8
            jr nz, .np
            ld hl, tp_init
            ld a, OBJ2B
            call obj_new
            ld a, [ncam_x]                  ; (the original's loader starts at the camera Game_InitObjs leaves,
            sub SC_CAM                      ;   SC_CAM px back, and loads what is outside the view as it moves
            ld [ncam_x], a                  ;   on behind the card: the objects only that sees (a ring at 296),
            jr nc, .c0                      ;   loaded at once)
            ld hl, ncam_x + 1
            dec [hl]
.c0:        ld hl, obj_load
            ld a, CARDB
            call far_call
            ld a, [ncam_x]
            add a, SC_CAM
            ld [ncam_x], a
            jr nc, .np
            ld hl, ncam_x + 1
            inc [hl]
.np:        ld hl, gc_wait2
            ld a, CARDB
            jp obj_setprg
; Game_FadeInPal / Game_InitCam: the fade a state a step; the card gone: the play
gc_wait2:   call cs_vw
            call gc_bgm
            call gc_fade
            ld a, $0C
            call og8
            cp 2
            ret nz
            ld [cd_on], a                   ; (2: the card's last step, the player has the keys: plr.s pad_ngp)
            ld hl, gc_play
            ld a, CARDB
            jp obj_setprg
gc_fade:    ld a, 2
            ldh [rSVBK], a
            ld a, [CD_T]
            cp 15
            jr nc, .x
            inc a
            ld [CD_T], a
            call cd_stage
.x:         ld a, 4
            ldh [rSVBK], a
            ret
; Game_StartPlay: plane 1 drawn (the screen rows with variants again, as the level has them), the card's
; slots, palette and interrupts given back, the HUD, the time, the player
gc_play:    call cs_vw
            call gc_bgm
            call gc_fade
            ld a, 2
            ldh [rSVBK], a
            ld c, 0
.r:         ld a, c
            add a, low(CD_ROWM)
            ld l, a
            ld h, high(CD_ROWM)
            ld a, [hl]
            and a
            jr z, .n
            push bc
            ld a, [dr0]                     ; row dr0 + RM + r: its counts down, then drawn again
            add a, RM
            add a, c
            ld [vy], a
            ld a, [dr0 + 1]
            adc a, 0
            ld [vy + 1], a
            ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld a, 1
            call line_out
            ld a, 1                         ; (put_rowr: WRAM 1 mapped)
            ldh [rSVBK], a
            ld hl, put_rowr
            call b0_call
            ld a, 2
            ldh [rSVBK], a
            pop bc
.n:         inc c
            ld a, c
            cp 19
            jr c, .r
            ld hl, SLOT_REF + $180          ; the pool's slots back to the cache
            ld b, $80
            xor a
.pf:        ld [hl+], a
            dec b
            jr nz, .pf
            ld a, 1
            ld [CD_OFF], a
            ld hl, bo_rsv                   ; (but a big boss's)
            ld a, BOSSB
            call far_call
            ld a, 4
            ldh [rSVBK], a
            xor a
            ld [cd_on], a
            ld [lvl_state], a               ; (the HUD shown from the next step: DoHUD_Main, byte_6714 = 1; objs.s hud_go)
            inc a
            ld [ctr_a], a                   ; (game.s ctr_tick)
            ld [ctr_b], a
            ld [cd_hud], a
            ld hl, SUP_PS                   ; (a start under water: Sonic's palettes for it once more over the
            ld a, [hl]                      ;   card's fade, which ends in the dry ones: plr.s death_chk)
            and $F0
            jr z, .dry
            or $0F
            ld [hl], a
.dry:       call cd_6714
            ld a, [cur_level]               ; (Chaotic Space: this object, the first, is the level's: chaos.s)
            cp 13 - LVL_BASE
            ld hl, cs_lobj
            ld a, CHAOSB
            jp z, obj_setprg
            jp obj_kill
cs_vw:      ld a, [cur_level]
            cp 13 - LVL_BASE
            ret nz
            ld hl, cs_view
            ld a, CHAOSB
            jp far_call

; DoAnimScript (obj2.s do_anim, bank 0: through b0_call, the card's bank back)
cd_danim:   ld hl, do_anim
            jp b0_call

; the picture between two steps (OAMMID) with Sonic's sprites after the card's (game.s, after spr_build, while
; the card shows): the Game Boy shows 10 sprites a line, and Sonic, the card's silhouette and its ACT share a
; few lines (13); the step's own picture keeps Sonic first, so those lines alternate instead of ACT losing cells
cd_rot:     ld a, 2
            ldh [rSVBK], a
            ld hl, OAMMID + 3               ; Sonic's: the leading entries in VRAM bank 1 with tiles below 32
            ld b, 0
.s:         bit 3, [hl]
            jr z, .se
            dec l
            ld a, [hl+]
            cp 32
            jr nc, .se
            inc b
            ld a, l
            add a, 4
            ld l, a
            cp 160
            jr c, .s
.se:        ld a, b
            and a
            jr z, .x
            cp 27
            jr nc, .x
            add a, a
            add a, a
            ld c, a                         ; C = their bytes
            ld hl, OAMMID                   ; them aside
            ld de, CD_TMP2
            ld b, c
.c1:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c1
            ld de, OAMMID                   ; the rest down (the entries in use only: spr.s spr_le, the
            ld a, [spr_le]                  ;   end; past it hidden, or the old ends of this rotation
            sub c                           ;   would pile up there)
            jr c, .x
            jr z, .c3s
            ld b, a
.c2:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c2
.c3s:
            ld hl, CD_TMP2                  ; them at the end
            ld b, c
.c3:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c3
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; the creator's (+08) byte at offset A -> A; <- E
cpg8:       ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld a, [hl]
            ret
cps8:       ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld [hl], e
            ret

; ---- the zone title card (ShowTitleCard .. TitleCard_Gone): +38 its front camera, +39 a timer, +3A the
; leaving's flags; +0C its signal (TCardAct); the creator's +0C: the game's (1 the objects, 2 the play)
tc_show:    ld e, 0
            ld a, $0C
            call os8
            ld e, $80
            ld a, $38
            call os8
            ld e, 10
            ld a, $39
            call os8
            ld e, $18
            ld a, $14
            call os8
            ld e, 0
            ld a, $3A
            call os8
            ld hl, $4E
            xor a
            call o_pal
            ld hl, $FAD0                    ; AniScr_3CFAD0
            ld b, $3C
            call o_script
            ld de, $50
            ld a, $12
            call os16
            ld de, $60
            ld a, $16
            call os16
            ld hl, tc_draw
            ld a, CARDB
            jp obj_setprg
tc_draw:    ld hl, ta_load                  ; TitleCard_Draw: its act sprite
            ld a, CARDB
            call obj_new
            ld hl, tc_wait
            ld a, CARDB
            call obj_setprg
tc_wait:    call tc_anim
            ld a, $39
            call og8
            dec a
            ld [hl], a
            ret nz
            ld hl, tc_slide
            ld a, CARDB
            jp obj_setprg
tc_slide:   ld a, $38
            call og8
            add a, $14
            ld [hl], a
            cp $14
            jr nc, .s
            ld [hl], 0
            ld de, $14
            ld a, $12
            call os16
            call tc_anim
            ld hl, tc_pose
            ld a, CARDB
            jp obj_setprg
.s:         cp $C0
            jr c, tc_anim
            cpl                             ; PosX = (-x & 255) + $14
            inc a
            ld e, a
            ld d, 0
            ld hl, $14
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            jr tc_anim
tc_pose:    call tc_anim
            ld a, $0C
            call og8
            and a
            ret nz
            ld e, $1E
            ld a, $39
            call os8
            ld hl, $FAD4                    ; AniScr_3CFAD4
            ld b, $3C
            call o_script
            ld hl, tc_hold
            ld a, CARDB
            call obj_setprg
tc_hold:    call tc_anim
            ld a, $39
            call og8
            dec a
            ld [hl], a
            ret nz
            ld e, 1
            ld a, $0C
            call cps8
            ld e, 13
            ld a, $39
            call os8
            ld hl, tc_hold2
            ld a, CARDB
            call obj_setprg
tc_hold2:   call tc_anim
            ld a, $39
            call og8
            dec a
            ld [hl], a
            ret nz
            ld e, 0
            ld a, $3A
            call os8
            ld e, 2
            ld a, $0C
            call os8
            ld hl, tc_out
            ld a, CARDB
            jp obj_setprg
tc_out:     ld a, $3A
            call og8
            cp 3
            jr z, .gone
            bit 0, a
            jr nz, .s
            ld a, $12                       ; its sprite off to the left
            call og16
            ld de, -$16
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            bit 7, d
            jr z, .a
            ld a, e
            cp -$10 + 1
            jr nc, .a
            ld a, $3A
            call og8
            or 1
            ld [hl], a
.a:         call cd_danim
.s:         ld a, $3A
            call og8
            bit 1, a
            jr nz, tc_cam
            ld a, $38
            call og8
            sub $16
            ld [hl], a
            cp $80
            jr nc, tc_cam
            ld [hl], 0                      ; (ClearScrollMap)
            ld a, $3A
            call og8
            or 2
            ld [hl], a
            jr tc_cam
.gone:      ld hl, tc_gone
            ld a, CARDB
            call obj_setprg
tc_gone:    ld a, $0C
            call og8
            cp 1
            ret nz
            ld e, 2
            ld a, $0C
            call cps8
            jp obj_kill
tc_anim:    call cd_danim
; TitleCard_Cam: the front camera; the picture the screen shows (the camera's a step late: the one before;
; none once the map is cleared)
tc_cam:     ld a, $3A
            call og8
            bit 1, a
            ld a, $FF
            jr nz, .p
            ld a, 2
            ldh [rSVBK], a
            ld a, [CD_PREV]
            ld c, a
            ld a, 32
            sub c
            ld c, a
            ld hl, nx_tab                   ; (x 120 twice: once the slide-in has shown picture 6, from 6 on)
            ld b, 0
            ld a, [CD_CUR]
            sub 6
            cp 5
            jr nc, .l
            ld hl, nx_tab + 6
            ld b, 6
.l:         ld a, [hl+]
            cp c
            jr z, .f
            inc b
            ld a, b
            cp 11
            jr c, .l
            ld b, $FF
.f:         ld a, 4
            ldh [rSVBK], a
            ld a, b
.p:         push af
            ld a, $38
            call og8
            ld c, a
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            ld [CD_PREV], a
            pop af
            jp cd_pic

; ---- the act sprite (TCardAct_*): +38 a timer; the creator's +0C: 1 when it is in place / gone, 2 to leave
ta_load:    ld e, $14
            ld a, $38
            call os8
            ld e, $18
            ld a, $14
            call os8
            ld hl, $4D
            xor a
            call o_pal
            ld hl, $4F
            ld a, 1
            call o_pal
            ld a, 2
            ldh [rSVBK], a
            ld a, [CD_DIR + 1]              ; (the level's kind: card.py)
            ld c, a
            ld a, 4
            ldh [rSVBK], a
            ld a, c
            cp 2
            jr nc, .none
            ld hl, $FAB8                    ; AniScr_3CFAB8: ACT 1, 3CFAC4: ACT 2
            and a
            jr z, .s
            ld hl, $FAC4
.s:         ld b, $3C
            call o_script
            ld de, -$1C
            ld a, $12
            call os16
            ld de, $62
            ld a, $16
            call os16
            ld hl, ta_wait
            ld a, CARDB
            jp obj_setprg
.none:      ld hl, ta_none
            ld a, CARDB
            call obj_setprg
ta_none:    ld a, $0C
            call cpg8
            cp 2
            ret nz
            jr ta_gone
ta_wait:    ld a, $38
            call og8
            dec a
            ld [hl], a
            ret nz
            ld hl, ta_in
            ld a, CARDB
            jp obj_setprg
ta_in:      ld a, $12
            call og16
            ld de, $14
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            bit 7, d
            jr nz, .a
            ld a, e
            cp $38
            jr c, .a
            ld de, $38
            ld a, $12
            call os16
            ld hl, ta_arrive
            ld a, CARDB
            call obj_setprg
.a:         jp cd_danim
ta_arrive:  ld e, 1
            ld a, $0C
            call cps8
            ld hl, ta_hold
            ld a, CARDB
            call obj_setprg
ta_hold:    call cd_danim
            ld a, $0C
            call cpg8
            cp 2
            ret nz
            ld e, 2
            ld a, $38
            call os8
            ld hl, ta_wait2
            ld a, CARDB
            jp obj_setprg
ta_wait2:   call cd_danim
            ld a, $38
            call og8
            dec a
            ld [hl], a
            ret nz
            ld hl, ta_out
            ld a, CARDB
            jp obj_setprg
ta_out:     ld a, $12
            call og16
            ld de, -$16
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            bit 7, d
            jp z, cd_danim
            ld a, e
            cp -$1C + 1
            jp nc, cd_danim
ta_gone:    ld e, 1
            ld a, $0C
            call cps8
            jp obj_kill

; ---- copied to RAM ------------------------------------------------------------------------------------
; stat_vec (12 bytes of WRAM 0): the line interrupt into WRAM 2
stat_ent:   push af
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            jp cd_isr
stat_ent_end:
; BOW (WRAM 7; main.s bo_vblk calls BOW_VBL = BOW + 3 in every V-Blank while bo_v is set)
bow_ent:    ret
            nop
            nop
            ld a, 2
            ldh [rSVBK], a
            jp cd_vblr
bow_ent_end:

; WRAM 2 CD_RAM: only relative jumps inside (the code runs where it is copied)
cram:
; the line interrupt (stat_vec: AF and the WRAM bank pushed, WRAM 2 mapped): the HUD's lines as view.s
; stat_isr, the card's band colours, the attributes' copy
cdisr:      ldh a, [rLYC]
            cp HUD_TOP
            jr z, .top
            cp HUD_BOT
            jr z, .bot
            push hl
            ld hl, CD_EVI
            ld a, [hl]
            inc [hl]
            add a, a
            add a, low(CD_EV)
            ld l, a
            ld a, [hl+]
            ldh [rLYC], a
            ld a, [hl]
            inc a
            jr z, .att
            ld l, a
            ld a, [CD_BL]                   ; (still black: the bands' colours not yet)
            and a
            jr nz, .sk
            ld a, l
            dec a
            ld hl, CD_LIVE
            add a, [hl]
            ld l, a
            push bc
            push de
            ld a, [CD_PP]
            ldh [rBCPS], a
            ld c, low(rBCPD)
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld e, a
.w:         ldh a, [rSTAT]                  ; (the line's H-Blank: the colours for the next line on)
            and 3
            jr nz, .w
            ld a, b
            ldh [c], a
            ld a, d
            ldh [c], a
            ld a, e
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
            pop de
            pop bc
            pop hl
.x:         jp cd_xs                        ; (the bank it found mapped back from ROM: main.s)
.sk:        pop hl
            jr .x
.bot:       ldh a, [rLCDC]
            res 0, a
            ldh [rLCDC], a
            jr .x
.top:       ldh a, [rLCDC]
            set 0, a
            ldh [rLCDC], a
            ld a, [CD_FIRST]
            ldh [rLYC], a
            xor a                           ; (the sound's banks: 0-255; cur_rbh)
            ld [MBC5_BANKH], a
            ei                              ; (snd_frame keeps WRAM 2 mapped for this code; an interrupt
            call snd_frame                  ;   over it maps back what it found)
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            jp cd_xs
.att:       pop hl
            ld a, [hd_attr]
            and a
            jr z, .x
.aw:        ldh a, [rHDMA5]
            bit 7, a
            jr z, .aw
            xor a
            ld [hd_attr], a
            ld a, 1
            ldh [rVBK], a
            ld a, high(MAPA)
            ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ldh a, [map_bk]
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, $80 | 63
            ldh [rHDMA5], a
            ld a, 1
            ldh [map_fl], a
            jr .x
; the V-Blank's part (bo_vblk: registers, banks kept; WRAM 2 mapped): the events from the first again, the
; staged palettes, the picture's tiles with the map copy that shows them; the card's interrupts off at its end
cdv:        call bo_flip                    ; (the map flip: main.s vbl_isr leaves it to the BOW code)
            xor a
            ld [CD_EVI], a
            ld a, [CD_PV]
            and a
            jr z, .np
            xor a
            ld [CD_PV], a
            ld [CD_BL], a
            ld hl, CD_PALS
            ld a, $80
            ldh [rBCPS], a
            ld c, low(rBCPD)
            ld b, 16
.b:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .b
            ld a, $80
            ldh [rOCPS], a
            ld c, low(rOCPD)
            ld b, 8
.o:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .o
            ld a, [CD_LIVE]
            xor low(CD_BUFA) ^ low(CD_BUFB)
            ld [CD_LIVE], a
            ldh a, [rLCDC]                  ; (the sprites on)
            or 2
            ldh [rLCDC], a
.np:        ld a, [CD_NEXT]                 ; a picture's map copy started: its tiles armed
            and a
            jr z, .nn
            ld a, [map_dirty]
            and a
            jr nz, .nn
            ld hl, CD_NEXT
            ld de, CD_ARM
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            xor a
            ld [CD_NEXT], a
.nn:        ldh a, [bo_flp]                 ; the copy shown (vbl_isr's flip): its tiles now
            and a
            jr z, .nf
            xor a
            ldh [bo_flp], a
            ld a, [CD_ARM]
            and a
            jr z, .nf
            dec a
            ld e, a
            xor a
            ld [CD_ARM], a
            inc a
            ldh [rVBK], a
            ld [MBC5_BANKH], a
            ld a, [CD_ARM + 1]
            ld [MBC5_BANKL], a
            ld a, [CD_ARM + 3]
            ldh [rHDMA1], a
            ld a, [CD_ARM + 2]
            ldh [rHDMA2], a
            ld a, $08                       ; (VRAM $8800)
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, e
            ldh [rHDMA5], a                 ; (a general DMA: done when this returns)
            ldh a, [cur_rbh]                ; (an rcopy interrupted keeps its high bank)
            ld [MBC5_BANKH], a
.nf:        ld a, [CD_OFF]                  ; the card over: the game's interrupt routines again
            and a
            ret z
            xor a
            ld [CD_OFF], a
            ldh [bo_v], a
            ld hl, BOW + 7                  ; (the jump's bytes: SLOT_CELL entries again; WRAM 2 mapped)
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld a, $C3                       ; the level's interrupt routines again (scr.s vec_init: not in
            ld [stat_vec], a                ;   bank 0)
            ldh [vbl_vec], a
            ld a, low(stat_isr)
            ld [stat_vec + 1], a
            ld a, high(stat_isr)
            ld [stat_vec + 2], a
            ld a, low(vbl_isr)
            ldh [vbl_vec + 1], a
            ld a, high(vbl_isr)
            ldh [vbl_vec + 2], a
            ret
; BC bytes from ROM bank 256 + A at HL to DE; the caller's bank (hbank) back
rcopy:      ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .c
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
cram_end:


section wram, $C2F0
cd_on:      ds 1                            ; the title card shows (bgc.s: no palette cycles)
b6714:      ds 1                            ; byte_6714 (cd_6714)
cd_hud:     ds 1                            ; the HUD hidden one step more (DoHUD_Main sees byte_6714 a step after Game_StartPlay)
