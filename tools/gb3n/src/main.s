; FF3 for the Game Boy Color: the native engine (owner, 2026-11-22: 100% native code, no NES
; layer). Written from what FF3's routines do (everything8215/ff3 disassembly); every game byte
; comes from the user's ROM at build time (tools/gb3n/data.py, build.py).
;
; Milestone 1: boot on a Color, a normal map from the ROM's data (layout, tileset metatiles,
; palettes, graphics), the party walking on it with FF3's passability rule.
;
; Memory: bank 0 code; map data bank MAPB (build.py): $4000 layout (32 x 32 metatiles), $4400
; metatile tables TL / TR / BL / BR / ATTR / P1 / P2 (256 each), $4B00 CGB palettes (BG 64, OBJ
; 64 bytes), $4C00 BG tiles (256, GB format), $5C00 the walking character (16 tiles).
; VRAM: BG tiles bank 0 $8000 (NES tile n = GB tile n), sprite tiles bank 1 $8000; BG map
; $9800 = a 16 x 16 metatile ring (map metatile (x, y) at cells (2x & 31, 2y & 31)).

; Map arrays in WRAM bank 1 (loaded per map from the packed banks, build.py pack): FF3 rewrites
; trigger tiles and their property bytes at run time, as on the NES ($7400, $0400-$06FF).
M_LAY      = $D000              ; 32 x 32 metatiles
M_TL       = $D400              ; metatile tables: TL / TR / BL / BR tile ids, palette, props 1 / 2
M_TR       = $D500
M_BL       = $D600
M_BR       = $D700
M_ATTR     = $D800
M_P1       = $D900
M_P2       = $DA00
M_FACE     = $DB00              ; facing (NES order: R 1, L 2, D 4, U 8) -> frame offset
M_FRAME    = $DB10              ; frames: TL, BL, TR, BR tile / CGB attribute pairs
M_ENT      = $DB80              ; the map's entry (64 bytes, build.py pack)
M_TT       = $DC00              ; the map's treasures (16) and triggers (16): 3A/9341
W_ENT      = $DBC0              ; world map: the entrance tiles' destination maps (64)
N_OBJ      = $C400
N_OB2      = $C500
S16_OAM    = $D000              ; the 8 x 16 sprite mode (btlbase.s / btlfx.s), WRAM bank 5: the OAM,
S16_K0     = $D100              ;   the slots' keys: top tile, its flips, bottom tile, its flips (64
S16_K1     = $D140              ;   each),
S16_K2     = $D180
S16_K3     = $D1C0
S16_W      = $D200              ;   the sprites gathered: y, x, tile, attributes (80),
S16_A      = $D340              ;   the slots' last use (the build count),
S16_PL     = $D380              ;   the pairs (the party's first): y, x, attributes, slot, key (40),
S16_IN     = $D500              ;   the effect's sprites (80: y, x, tile, GB attributes),
s16_sum    = $D640              ;   the build's variables;
s16_wn     = $D642
s16_pn     = $D643
s16_i      = $D644
s16_j      = $D645
s16_t      = $D646
s16_bk     = $D64A              ;   (the bank before the build, the bottom key kept)
s16_x      = $D64B
S16_STG    = $D000              ; WRAM bank 6: the slots' composed tiles (56 x 32 -> VRAM bank 1 $00-$6F),
S16_MIR    = $D800              ;   a mirror of VRAM bank 1 tiles $00-$7F
GR_REC     = $D800              ; WRAM 2: the menus' window gradient (ui.s, text.s gr_stat)
GR_RMP     = $D300              ; (the four ramps at the fade's step: 64 x RGB555)
GR_RMPN    = $D280              ; (WRAM 2: ui.s u_grramp's staging copy of GR_RMP, 128 bytes;
; the dialogue box's colour and gradient (ui.s dg_init, extras.s dg_vbl / dg_stat)
DG_COL     = $DEC0              ; WRAM 1: the ramp (16 x RGB555)
dg_i       = $DEE0              ;   the level shown now
dg_flat    = $DEE1              ;   1: Gradient off (one colour)
dg_bcps    = $DEE2              ;   the box palette's colour 2 (BCPS, auto-increment)
UF_DBM     = $D6C0              ; WRAM 2: the pool's changed tiles since the last send (24 bytes: uflush.s)
DG_Q       = 6                  ;   the letters' palette (the box's inside; the frame keeps 3 / 7)
dg_sh      = $DEE3              ;   colour 1 on the box's lines: the letters' shadow (the font's
                                ;   shadow pixels, build.py shadow_font), a quarter of the colour as
                                ;   the menus' (u_wcol), in DG_Q (the frame keeps its grey)
GR_RNEW    = $D27F              ;   its colour count when new: wipe.s gr_vbl copies it in)
GR_DIRTY   = $D27E              ; (WRAM 2: the windows changed since ui.s u_grbuild last ran)
GS         = $C800              ; FF3's save block $6000-$63FF (npc switches at +$80)
; the MP modes (mpx.s, bank CODE15; data in MPD_BANK)
MP_MODE    = GS + $12
MP_POOL    = GS + $30           ; (2 a member, little-endian)
PT_F       = GS + $38           ; the play time: frames, seconds, minutes, hours (2) - pt_tick
SC_MARK    = GS + $13           ; FF3's unused save bytes: the hidden codes (kn.s): $5A the Sound Test code,
KN_MARK    = GS + $15           ;   $A5 the Konami Code, the EXP / Gil / Capacity multipliers (0 Normal, 1 2X,
KN_EXP     = GS + $16           ;   2 4X, 3 8X, 4 12X; with the Sound Test code 5 24X, 6 48X, 7 64X, 8 128X),
KN_GIL     = GS + $17           ;   No Encounters (1 on)
KN_CP      = GS + $18
SC_NOENC   = GS + $1F
MPD_COST   = $4000
MPD_W      = $4038
MPD_JOB    = $4040
MPD_TAB    = $4060

mp_m       = $FFF8              ; (HRAM after equip.s's Z_ $FFB0-$FFF7) the member's offset ($40 i)
mp_l       = $FFF9              ; a level 0-7
mp_s       = $FFFA              ; a spell ($C8-$FF) / a mode
mp_v       = $FFFB              ; a 16-bit result (2)
mp_t       = $FFFD              ; (2)

MSTK       = $D700              ; WRAM 5: the map stack, STK_MAX entries of group, map, x, y (FF3 keeps
STK_MAX    = 45                 ;   them on the CPU stack: 3F/E2A1, refused below SP $20 - 45 maps under
                                ;   a world map; bank 5's S16 area ends at $D64B, Sight uses the bank
                                ;   only on a world map, where the stack is empty)
N_ANIM     = $DD00              ; 3B/B41A animation frames (CGB attributes), 256 bytes (WRAM bank 1)
N_RNG      = $CD00              ; fix:FE00 random number table
EV_DLG     = $C600              ; FF3 $0740: the person's dialogue ids (32)
EV_TRIG    = $C640              ; FF3 $7B00: the loaded trigger script (64)
MC_MAP     = $D000              ; canvas (WRAM bank 2): 32 x 18 tile codes
MC_ATTR    = $D400              ;   and attributes
MP_T       = $70                ; VRAM bank 1 tiles: MP digits 0/-9/, 0-9
JOB_T      = $20                ;   job names, 12 a member
SN_T       = $84                ;   small numbers (gil, capacity): 12
PAL_TXT    = $07                ; attributes: palette 7 (window / white text), bank 0 tiles
PAL_HP     = $04                ;   palette 4 (green HP; 5 orange, 6 pink)
STEP       = 16                 ; frames per metatile (a pixel a frame)
PX0        = 72                 ; the party's 16 x 16 sprite at screen (72, 64)
PY0        = 64
LCDC_ON    = %11010011          ; LCD on, BG $9800, tiles $8000, sprites on (8 x 8), window map
                                ;   $9C00 (the window itself on while a box shows: bit 5)
WIN_ROWS   = 6                  ; the dialogue box: 6 rows of the window layer (text.s)
WIN_LINE   = 48                 ;   the first screen line under it
QMAX       = 32                 ; queued metatiles (a column / row of the view: 12)

section bank 0, $0000
; WRAM banks 7-1 (ends on bank 1) and HRAM cleared at boot (Lot Check)
wram_clr:   ld b, 7
.wb:        ld a, b
            ldh [rSVBK], a
            ld hl, $D000
            xor a
.wc:        ld [hl+], a
            bit 5, h                        ; (to $E000)
            jr z, .wc
            dec b
            jr nz, .wb
            inc b
            ld a, b
            ldh [rSVBK], a
            ld hl, $FF80
            ld de, $7F
            jp memclr
; text.s gr_stat: LYC = B, the next record's line - 1. LY could reach B between gr_stat's check and
; this write: that line's match then passed unseen, no interrupt came for the rest of the frame and
; its lower windows showed the flat colour (the gradient flickered on menu fades, when the main loop's
; work made the handler start late). So LY is read again: reached, the record is taken at once (its
; request, if any, dropped).
gr_lyc:     ld a, b
            ldh [rLYC], a
            ldh a, [rLY]
            cp b
            jp c, gr_stat.end
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            jp gr_stat.rec
; rst $30: the battle banks' cross-bank stubs (build.py: rst $30 / db bank / dw routine, 4 bytes)
section bank 0, $0030
rst_far:    jp far_s
; (load_map .masked, after the view) load_map's H-Blank copies off (lm_blk set them on for the tiles),
; then the V-Blank (no rst $38 anywhere: its vector's bytes are free)
lm_cw:      xor a
            ld [vc_blk], a
            jp wait_vbl

section bank 0, $0040
            jp vblank
; (dv_fl) a row's entries now, each at an H-Blank's start (q_flush), no interrupt between
dv_q:       di
            call q_flush
            reti
section bank 0, $0048
            jp stat_isr
            ds 5
            jp snd_tmr                      ; ($0050: the timer - the music at 60.0988 Hz, snd.s)
; (the unused interrupt vectors' room: serial and joypad are never enabled)
; (vcopy's DMA with the screen black - uflush.s fld_gfx at a menu's close: vc_blk) the blocks by H-Blank DMA
; in the frame's lines, a block a line, ending by line 137 (the V-Blank's own copies after); the source's
; ROM bank stays mapped - the interrupts off till the last block (the line handler's sound switches banks)
vc_hb:      di                              ; (the line read and the start together)
            ldh a, [rLY]                    ; (a run starts by line 127: 8 blocks at least)
            cp 128
            jr c, .go
            ei
            cp 144
            call c, wait_vbl
            di                              ; (in the V-Blank: a general DMA, 12 blocks a
            ldh a, [rLY]                    ;  line to line 150)
            sub 150
            jr nc, .s0
            cpl
            inc a
            ld c, a
            add a, a
            add a, c
            add a, a
            add a, a
            ld c, a
            ld b, 0
            jr .r
.s0:        ei
.s:         ldh a, [rLY]                    ; (to the V-Blank's end)
            cp 144
            jr nc, .s
            jr vc_hb
.go:        ld b, a
            ld a, 136
            sub b
            ld c, a                         ; C = the room (9-136 blocks), 128 at most
            ld b, $80                       ; (H-Blank mode)
            cp 129
            jr c, .r
            ld c, 128
.r:         ld a, [vc_left]
            and a
            jr z, .n                        ; (0 = 256 left)
            cp c
            jr nc, .n
            ld c, a
.n:         ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ld a, [vc_bank]
            ldh [rVBK], a
            ld a, c
            dec a
            or b
            ldh [rHDMA5], a
.w:         ldh a, [rHDMA5]                 ; (done: $FF)
            inc a
            jr nz, .w
            ldh [rVBK], a
            ei
            ld a, c                         ; HL, DE += 16 C
            swap a
            ld b, a
            and $F0
            add a, l
            ld l, a
            ld a, b
            and $0F
            adc a, h
            ld h, a
            ld a, c
            swap a
            ld b, a
            and $F0
            add a, e
            ld e, a
            ld a, b
            and $0F
            adc a, d
            ld d, a
            ld a, [vc_left]
            sub c
            ld [vc_left], a
            jr nz, vc_hb
            ret
; (uflush.s hb_pics) the same from ROM bank A, the caller's bank back
hb_romb:    ld [MBC5_BANKL], a
            call vc_hb
            ld a, [code_bank]
            ld [MBC5_BANKL], a
            ret
; (draw_view, masked: the screen black) each row written at once in the frame's H-Blanks when the lines
; before the V-Blank hold it (12 entries, a line each), else by the V-Blank as before: two rows a V-Blank
; held a map's load six frames (every battle's end, every door)
dv_fl:      ldh a, [rLY]                    ; (in the V-Blank, its handler done: at once too)
            cp 128
            jr c, .q
            cp 144
            jp c, wait_vbl
.q:         jp dv_q
section bank 0, $0100
            nop
            jp start

section bank 0, $0150
start:      di
            ld sp, $C800                    ; (WRAM 0: the menus switch WRAM banks)
            cp $11                          ; (Color only: other models get the message)
            jr z, .cgb
            ld a, CODE6                     ; (wipe.s dmg_msg9: never returns)
            ld hl, dmg_msg9
            jp far_call
.cgb:       xor a
            ldh [rIE], a
            ldh [rNR52], a
            ldh a, [rKEY1]                  ; double speed
            bit 7, a
            jr nz, .fast
            ld a, 1
            ldh [rKEY1], a
            ld a, $30
            ldh [rP1], a
            stop
.fast:      ld hl, $C000                    ; memory cleared (Lot Check: nothing assumed; inline:
            ld bc, $2000                    ;   the stack is in it)
.clr:       xor a
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .clr
            call wram_clr                   ; (WRAM 2-7, HRAM)
            ld a, CODE10                    ; VRAM cleared, the LCD left on behind black palettes
            ld hl, boot_vclr                ;   (an LCD turned off shows white on the Color: a
            call far_call                   ;   frame of it at every soft reset / suspend - cfgs.s)
            ld a, CODE10                    ; (the DMA routines to HRAM, the dialogue box's
            ld hl, boot_misc                ;   attributes: cfgs.s)
            call far_call
            call npc_boot
            ld a, CODE10                    ; (the APU, the zombie-mode test: cfgs.s)
            ld hl, boot_snd
            call far_call
            ld a, CODE15                    ; (Config's settings: the defaults, then cart RAM's -
            ld hl, cf_defs                  ;   cfgs.s)
            call far_call
            ld a, CODE10
            ld hl, cfg_load
            call far_call
            ldh a, [rLCDC]                  ; (in a V-Blank: palette writes in the frame's lines
            bit 7, a                        ;   are dropped by the hardware - Lot Check, the strict
            jr z, .pu                       ;   checker; interrupts are still off here)
.pw:        ldh a, [rLY]
            cp 144
            jr c, .pw
.pu:        call pal_up                     ; (black: nothing shows white)
            ld a, LCDC_ON
            ldh [rLCDC], a
            ld a, 1
            ld [lcd_is], a
            ld a, 7                         ; the window: top left, cut by LYC
            ldh [rWX], a
            xor a
            ldh [rWY], a
            ld a, WIN_LINE - 1
            ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            ld a, 120                       ; (the music's timer: 8192 Hz in double speed, 136 +
            ldh [rTMA], a                   ;   79/256 counts a tick - snd.s snd_tmr)
            ld a, 4
            ldh [rTAC], a
            xor a
            ldh [rIF], a
            ld a, 7                         ; (V-Blank, STAT, timer)
            ldh [rIE], a
            ei
            ld a, TITLE                     ; the boot screens (tests: build.py --map / --group)
            and a
            jr z, .direct
            ld a, CODE1
            ld hl, tl_flow
            call far_call
            xor a                           ; (the title's menus are gone: no gradient of theirs held
            ldh [gr_held], a                ;   for a fade-in, none running - their line interrupts
            ld a, [wp_on]                   ;   would recolour the field and keep the dialogue box
            cp 2                            ;   from setting up its own colours: tw_page9)
            jr nz, .tw
            xor a
            ld [wp_on], a
.tw:        ld a, [tl_res]
            cp 2
            jr z, .go                       ; (a suspend point: its place restored)
            cp 1
            jr z, .file
            xor a                           ; new game: map 0 (the opening), from world 0 at
            ld [cur_grp], a                 ;   FF3's start position ($6009 / $600A + 7)
            ld [cur_map], a
            ld [cur_world], a
            ld a, [GS + $0A]
            add a, 7
            ld c, a
            ld a, [GS + $09]
            add a, 7
            ld b, a
            xor a
            call stk_at
            ld a, 3
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld [hl], c
            call stk_end
            ld a, 1
            ld [stk_n], a
            ld a, $FF
            ld [px], a
            jr .go
.file:      ld a, [GS + $08]                ; a file: its world map at its position
            ld [cur_world], a
            add a, 3
            ld [cur_grp], a
            xor a
            ld [cur_map], a
            ld [stk_n], a
            ld a, [GS + $09]
            add a, 7
            ld [px], a
            ld a, [GS + $0A]
            add a, 7
            ld [py], a
            jr .go
.direct:    ld a, START_GRP
            ld [cur_grp], a
            cp 3                            ; (the world: group 0 / 1 = world 0 / 1, 2 = world 2,
            jr c, .wd                       ;   3 + w = world map w)
            sub 3
.wd:        ld [cur_world], a
            ld a, START_MAP
            ld [cur_map], a
            ld a, START_X                   ; ($FF: the map's own start position)
            ld [px], a
            ld a, START_Y
            ld [py], a
.go:        ld a, TEST_SONG                 ; (test builds: build.py --song)
            cp $FF
            call nz, snd_song
            call load_map

; ---- main loop: one engine frame per GB frame
main:       call wa_vbl                     ; (the frame wait, the world maps' water: water.s)
            xor a                           ; (the field may use the pool's VRAM: the menus' copy of
            ld [uf_shok], a                 ;   it is not what shows any more: uflush.s)
            call read_pad
            ldh a, [pad]                    ; newly pressed buttons
            ld b, a
            ld a, [pad_old]
            cpl
            and b
            ld [pad_new], a
            ld a, b
            ld [pad_old], a
            ld [mpad], a
            ld a, [moving]                  ; the party standing (fix:E20F):
            and a
            jr nz, .mv
            ld a, [act]                     ;   a pending trigger (from an event)
            and a
            jr z, .na
            call act_held                   ;   (an entrance a step put on hold for the guest: its
            jp nz, .mv                      ;   frames go on - not an event's, which go at once)
            ld a, [act]                     ;   (do_act takes the trigger in A)
            call do_act
            jr main
            ld a, [m_title]                 ;   the map's title (fix:E24D)
            cp $FF
            jr z, .na
            ld c, a
            ld a, $FF
            ld [m_title], a
            ld a, 1
            call dlg_show
            jr main

.na:
; [TEST] (test hooks: removed by build.py --release; their body in bank CODE10, extras.s tst_run)
            ld a, [tst_choc]                ;   ($A5 the fat chocobo, $B0 the battle tst_btl, $D0-$EF an
            and a                           ;     event command, $F0-$FF a special animation)
            jr z, .nt
            ld a, CODE10
            ld hl, tst_run
            call far_call
            jp main
; [/TEST]
.nt:        ld a, [ev_on]                   ;   an event: one command, its party moves only
            and a
            jr z, .inp
            call ev_step                    ; (ev_pad: the last command's step, kept through a $FE
            ld a, [ev_pad]                  ;   fetch frame as FF3's $20 - ev_step)
            ld [mpad], a
            jr .mv
.inp:       ld a, [cut_req]                 ;   a cutscene pending (fix:E2F8)
            and a
            jr z, .inp0
            call cut_go
            jp main
.inp0:      ld a, [veh_jn]                  ;   (no buttons while the Invincible jumps: 3E/C1EA)
            and a
            jr nz, .mv
            ld a, [pad_new]                 ;   A: talk (fix:EA26); on a world map the vehicles
            bit 0, a                        ;     (fix:C2B7)
            jr z, .st
            ldh a, [is_world]
            and a
            jr z, .tk
            ld a, CODE10                    ; (vehx.s)
            ld hl, veh_a
            call far_call
            jr .st
.tk:        call talk
.st:
            ld a, [pad_new]                 ;   Start: the menu (fix:E340)
            bit 3, a
            jr z, .sl
            ld a, CODE11                    ; (the new main menu: mm.s)
            ld hl, mn_open
            call far_call
            jr main
.sl:        bit 1, a                        ;   B on a world map: the Invincible (fix:C282);
            jr z, .sl0                      ;     on a map: the guest (fix:EA9C)
            ldh a, [is_world]
            and a
            jr z, .gb
            call veh_b
            jr .gb1
.gb:        ld a, 1
            ld [tk_b], a
            call talk
            xor a
            ld [tk_b], a
.gb1:       ld a, [pad_new]
.sl0:       bit 2, a                        ;   Select: the next member walks (fix:F72C; the
            jr z, .mv                       ;     owner: FF3's own; Config / Suspend in the
            call next_char                  ;     main menu, Extras on the title)
            jr main
.mv:        call move
            call g_frame
            call calc_pp
            call make_oam
            call g_draw
            call npc_frame
            call veh_late
            ld a, CODE9                     ; (a town's water: the party's reflection, refl.s)
            ld hl, rf_frame
            call far_call
            ldh a, [is_world]               ; (the world map's objects: anim.s)
            and a
            jr z, .nw
            ld a, CODE6
            ld hl, w_objs
            call far_call
.nw:
            ld a, DLG_TEST                  ; (test builds: A shows dialogue DLG_TEST of the
            and a                           ;   people's table)
            jr z, main
            ldh a, [pad]
            bit 0, a
            jr z, main
            ld a, DLG_TEST_T
            ld c, DLG_TEST
            call dlg_show
            jr main

wait_vbl:   ld a, [bv_on]                   ; (battle: the windows' changed rows in the small
            and a                           ;   font first, btlvwf.s)
            jr z, .w0
            ld a, [m_dirty]
            and a
            jr z, .w0
            push bc
            push de
            push hl
            ld a, [rom_bank]                ; (the bank mapped now, not code_bank: a copy can be
            push af                         ;   waiting with its source bank in the window)
            ld a, CODE3
            ld hl, bv_conv
            call far_call
            pop af
            ld [MBC5_BANKL], a
            pop hl
            pop de
            pop bc
.w0:        ld a, $10                       ; (FF1's [50]: the soft reset from every frame wait,
            ldh [rP1], a                    ;   fades and cutscenes included - A + B + Start +
            ldh a, [rP1]                    ;   Select held; before the wait: after it, it made
            ldh a, [rP1]                    ;   the return a line later, and the battle's V-Blank
            ldh a, [rP1]                    ;   windows - btlwipe.s mw_vbl, water.s vc_win - were
            and $0F                         ;   missed for good)
            jr z, soft_rst
            ld a, $30
            ldh [rP1], a
            xor a
            ldh [vbl_flag], a
.w:         halt
            ldh a, [vbl_flag]
            and a
            jr z, .w
            ret

; ---- V-Blank: OAM, scroll, queued metatiles
vblank:     push af
            push bc
            push de
            push hl
            ldh a, [rVBK]                   ; (the VRAM bank kept: a copy into bank 1 can be
            push af                         ;   interrupted; the handler's copies leave bank 0)
            ld a, [wp_on]                   ; (a screen wipe: its window and edges first, while
            and a                           ;   the V-Blank lasts; wipe.s)
            call nz, wp_vbl0
            ld a, [uf_go]                   ; (a menu's send due: its own sprite copy, uflush.s)
            and a
            jr nz, .od
            ld a, [s16_on]                  ; (battle magic: 8 x 16 sprites, btlfx.s)
            and a
            jr z, .o8
            call s16_vbl
            jr .od
.o8:        ldh a, [rLCDC]
            res 2, a
            ldh [rLCDC], a
            call hram_dma
.od:        ldh a, [pal_dirty]              ; (the palettes first: the menus' copies after them take
            and a                           ;   the rest of the V-Blank - before them, they stopped at
            jr z, .np                       ;   line 149 to leave the palettes room, and a fade's
            ldh a, [rLY]                    ;   frames, palettes due in each, sent no tiles at all)
            cp 150                          ; (2.4 lines of writes: begun past line 149 they ran out
            jr c, .pu                       ;   of the V-Blank and the last colours were lost - then
            ld hl, pal_late                 ;   the next V-Blank, still dirty; only once, so a screen
            ld a, [hl]                      ;   always that late still gets its colours)
            and a
            ld [hl], 1
            jr z, .np
.pu:        xor a
            ld [pal_late], a
            call pal_up
.np:        ld hl, uf_vbe                   ; (the menus' early copies: uflush.s)
            call cx10
            ldh a, [scx]
            ldh [rSCX], a
            ld a, [wp_on]                   ; (a wipe's split sets the upper half's SCY itself:
            and a                           ;   written here after it, the upper half stood still
            jr z, .sy                       ;   while the lower slid)
            ld a, [wp_split]
            and a
            jr nz, .nsy
.sy:        ldh a, [scy]
            ldh [rSCY], a
.nsy:       call q_flush
            call win_vbl
            call menu_vbl
            ld a, [wp_on]
            and a
            jr nz, .wpx
            ldh a, [rLCDC]                  ; the dialogue window (cut at line WIN_LINE) or a
            res 5, a                        ;   menu (the whole screen)
            ld b, a
            ld a, [win_on]
            ld c, a
            ld a, [menu_on]
            or c
            jr z, .w
            set 5, b
.w:         ld a, b
            ldh [rLCDC], a
.wpx:       call uf_vbl                     ; (menus: the hidden bank's missing tiles, uflush.s)
            ld a, 1
            ldh [vbl_flag], a
            ldh a, [vbl_cnt]                ; (a V-Blank count: the cutscenes' pacing)
            inc a
            ldh [vbl_cnt], a
            pop af
            ldh [rVBK], a
            pop hl
            pop de
            pop bc
            pop af
            reti

; the play time (FF1's [22]): FF3's unused save bytes $6038-$603C - ticks, seconds, minutes, hours
; (16 bits) - counted by the music's timer (snd.s snd_tmr, 60.0988 a second: 60 ticks a second, 61
; in each tenth, so 601 in ten seconds - real time within 0.002 %; not in the V-Blank, whose end it
; made a line later), held while a save sums and copies the block (save.s sv_write); a value out of
; range (an old save) just rolls over
pt_tick:    ld a, [pt_hold]
            and a
            ret nz
            ld hl, PT_F + 1
            ld a, [hl-]                     ; (seconds mod 10 = 9: 61 ticks)
.m:         sub 10
            jr nc, .m
            inc a
            ld b, 60
            jr nz, .t
            inc b
.t:         inc [hl]
            ld a, [hl]
            cp b
            ret c
            ld [hl], 0
            inc l
            ld b, 2
.l:         inc [hl]
            ld a, [hl]
            cp 60
            ret c
            ld [hl], 0
            inc l
            dec b
            jr nz, .l
            inc [hl]
            ret nz
            inc l
            inc [hl]
            ret

pal_black:  ld hl, pal_sh                   ; all black, shown at the next V-Blank
            ld de, 128
            call memclr
            ld a, 1
            ldh [pal_dirty], a
            jp wait_vbl
; ---- joypad: pad = held (bit 0 A, 1 B, 2 Select, 3 Start, 4 Right, 5 Left, 6 Up, 7 Down)
read_pad:   ld a, $20
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            swap a
            ld b, a
            ld a, $10
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            cpl
            and $0F
            or b
            ld b, a                         ; (Lot Check: opposite directions held together count
            and $30                         ;   as neither)
            cp $30
            jr nz, .h
            res 4, b
            res 5, b
.h:         ld a, b
            and $C0
            cp $C0
            ld a, b
            jr nz, .v
            and $3F
.v:         ldh [pad], a
            ld a, $30
            ldh [rP1], a
            ldh a, [pad]                    ; A + B + Start + Select: the soft reset (Lot Check:
            and $0F                         ;   cart RAM off, sound off, the boot path)
            cp $0F
            ret nz
soft_rst:   di                              ; (also event $D8: event.s)
            xor a
            ld [$0000], a
            ldh [rNR52], a
            ld a, $10                       ; (the buttons let go first: the title takes none of
            ldh [rP1], a                    ;   them as input - FF1's [50])
.u:         ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            and $0F
            cp $0F
            jr nz, .u
            ld a, $11
            jp start

; ---- load map cur_map of group cur_grp: LCD off (V-Blank), the entry, layout, tileset tables,
; tiles, character, palettes; the start position when px = $FF
load_map:   ld a, 1                         ; (the map's tables go to WRAM bank 1, whichever
            ldh [rSVBK], a                  ;   screen called: the title, a menu, an event)
            ld a, [lcd_is]
            and a
            call z, lcd_off
            ld a, [cur_grp]
            cp 3
            jp nc, .world
            xor a
            ldh [is_world], a
            ld a, $3F
            ldh [cmask], a
            ld a, [cur_grp]                 ; the entry: bank MT_BANK + group, $4000 + 64 id
            add a, MT_BANK
            ld [MBC5_BANKL], a
            ld a, [cur_map]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $40
            ld h, a
            ld de, M_ENT
            ld bc, 64
            call memcpy
            ld a, [M_ENT + 7]
            ld [fill_mt], a
            ld a, [M_ENT + 11]              ; the map's exit (3A/9353: $0730)
            ld [map_exit], a
            ld a, [px]
            inc a
            jr nz, .pos
            ld a, [M_ENT + 5]
            ld [px], a
            ld a, [M_ENT + 6]
            ld [py], a
.pos:       ld a, [M_ENT + 0]               ; layout -> M_LAY
            ld [MBC5_BANKL], a
            ld a, [M_ENT + 1]
            ld h, a
            ld l, 0
            ld de, M_LAY
            ld bc, $400
            call memcpy
            call .tset
            ld a, [cur_grp]                 ; treasures / triggers: TT_BANK + group, 32 id
            add a, TT_BANK
            ld [MBC5_BANKL], a
            ld a, [cur_map]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $40
            ld h, a
            ld de, M_TT
            ld bc, 32
            call memcpy
            ld a, [M_ENT + 8]               ; the map title (shown once the map is up, when
            call mp_set                     ;   arriving from a world map: fix:E8C6)
            call init_trig
            ld a, CODE10                    ; (the passages opened on this map: again after a
            ld hl, pass_np                  ;   battle's reload; then the npcs - cfgs.s)
            call far_call
            jp .gfx
.world:     sub 3                           ; world map w: its entry and entrance table (bank
            ld [cur_world], a               ;   WLD_BANK $7000 / $7400 + 64 w)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $70
            ld h, a
            ld a, WLD_BANK
            ld [MBC5_BANKL], a
            push hl
            ld de, M_ENT
            ld bc, 64
            call memcpy
            pop hl
            ld a, h
            add a, 4
            ld h, a
            ld de, W_ENT
            ld bc, 64
            call memcpy
            ld a, 1
            ldh [is_world], a
            call mp_wc                      ; (cmask $FF; no place)
            nop
            ld a, [px]                      ; (no position: FF3's new-game one, 41 + 7, 47 + 7)
            inc a
            jr nz, .wp
            ld a, 48
            ld [px], a
            ld a, 54
            ld [py], a
.wp:        call .tset
            call w3_fix                     ; (3A/8FD8: world 3's statues and gate)
            call load_npcs
            jp .gfx
.tset:      ld a, [M_ENT + 12]              ; tileset tables -> M_TL..M_P2 (bank e[12])
            ld [MBC5_BANKL], a
            ld a, [M_ENT + 4]
            ld l, 0
            ld h, a                         ; $4000 + $700 ts
            add a, a
            add a, a
            add a, a
            sub h                           ; 7 ts
            add a, $40
            ld h, a
            ld de, M_TL
            ld bc, $700
            jp memcpy
.gfx:       ld a, [lcd_is]                  ; a load during play: the picture behind black
            and a
            jr z, .vram
            call lm_blk                     ; (the tiles' copies below by H-Blank DMA too: vc_blk)
.vram:      ld a, [M_ENT + 2]               ; BG tiles -> VRAM bank 0 $8000
            ld [MBC5_BANKL], a
            ld a, [M_ENT + 3]
            ld h, a
            ld l, 0
            ld de, $8000
            ld b, 0                         ; (256 blocks)
            xor a
            call wa_vcopy                   ; (the water's full step next: water.s)
            ld a, CODE6                     ; (3E/DD2D: the one shown fallen: the next standing)
            ld hl, ch_live
            call far_call
            call char_gfx                   ; the walking character -> VRAM bank 1 $8000
            call veh_gfx                    ; (world maps: the vehicles' tiles)
            ld a, SPR_BANK                  ;   its frames -> M_FACE / M_FRAME
            ld [MBC5_BANKL], a
            ld hl, $7F00
            ld de, M_FACE
            ld bc, $50
            call memcpy
            call npc_gfx
            ld a, [px]                      ; the party's destination tile
            ld [ppx], a
            ld a, [py]
            ld [ppy], a
            call map_pals
            call g_init                     ; (3D/B627: the guest at the party's tile)
            call g_gfx
            xor a
            ld [mcount], a
            ld [moving], a
            call set_scroll
            ld a, [lcd_is]
            and a
            jr nz, .masked
            ld a, 1                         ; boot (LCD off): the whole view written at once
            ld [q_direct], a
            call draw_view
            xor a
            ld [q_direct], a
            call pal_up
            jp map_enter

.masked:    call draw_view                  ; (a row at a time in the H-Blanks: dv_fl)
            call lm_cw
            ld a, 1
            ldh [pal_dirty], a
            call wait_vbl
            call map_song
            ld a, [wp_on]                   ; (after a wipe out: the wipe in, then the map's events)
            and a
            call nz, wipe_in0
            jp map_enter

; the map's palettes: the 32 NES colours (M_ENT + 16) through NES_RGB -> the shadow (BG 0-31,
; OBJ 64-95; uploaded in V-Blank, or now), the walking character's colours
map_pals:   ld hl, pal_sh
            ld de, 128
            call memclr
            ld hl, M_ENT + 16
            ld bc, pal_sh
.pc:        push bc
            call nes_col
            pop bc
            ld [bc], a
            inc bc
            ld a, d
            ld [bc], a
            inc bc
            ld a, c
            cp low(pal_sh + 32)
            jr nz, .p1
            ld bc, pal_sh + 64
.p1:        cp low(pal_sh + 96)
            jr nz, .pc
            jp char_pal

; the map's song (fix:E8CE): map property byte 10; bit 7: the song from conditional trigger
; script $38 + n (2C/8870, 3C/9319), as event command $F8; a world map's from snd_world
map_song_r: call map_song                    ; (from a code bank: its bank back after)
            jp rbank
q_mt_r:     call q_mt                       ; (from a code bank: a world map's read switches banks)
            jp rbank
map_song:   ld a, TEST_SONG                 ; (test builds, build.py --song: that song throughout)
            cp $FF
            ret nz
            ldh a, [is_world]
            and a
            jp nz, snd_world
            ld a, [M_ENT + 9]
            bit 7, a
            jp z, snd_song
            and 7
            add a, a
            add a, low($4870)
            ld l, a
            ld h, high($4870)
            ld a, EVT_BANK
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call ev_trig
            call ev_check
            jp snd_f8

; fix:E865 / E884: the start tile gives the z-level; a type-F trigger there runs its event
map_enter:  ldh a, [is_world]
            and a
            ret nz
            ld a, [px]
            ld e, a
            ld a, [py]
            ld d, a
            call map_at
            ld l, a
            ld h, high(M_P1)
            ld a, [hl]
            ld b, a
            and 3
            ld [zlev], a
            bit 7, b
            ret z
            inc h
            ld a, [hl]
            cp $F0
            ret c
            and $0F
            jp trig_ev

; the whole view: rows py - 5 .. py + 6, columns px - 5 .. px + 6
draw_view:  ld a, [py]
            sub 5
            ld d, a
            ld c, 12
.row:       ld a, [px]
            sub 5
            ld e, a
            ld b, 12
.col:       push bc
            push de
            call q_mt
            pop de
            pop bc
            inc e
            dec b
            jr nz, .col
            inc d
            ld a, [q_direct]                ; (masked: each row in the H-Blanks, or the V-Blank:
            and a                           ;   dv_fl)
            jr nz, .nx
            push bc
            push de
            call dv_fl
            pop de
            pop bc
            nop                             ; (bank 0's code after it kept in place)
            nop
            nop
            nop
.nx:        dec c
            jr nz, .row
            ret

; palettes: the shadow -> CGB palette RAM (V-Blank or LCD off)
pal_up:     ld a, $80                       ; (8 bytes a pass: half the V-Blank lines the plain
            ldh [rBCPS], a                  ;   loop took - room for the menus' tile copies after)
            ldh [rOCPS], a
            ld hl, pal_sh
            ld c, low(rBCPD)
            ld b, 8
.b:
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            dec b
            jr nz, .b
            ld c, low(rOCPD)
            ld b, 8
.o:
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            ld a, [hl+]
            ld [c], a
            dec b
            jr nz, .o
            xor a
            ldh [pal_dirty], a
            ret

; B blocks of 16 bytes HL (ROM) -> DE (VRAM bank A): directly with the LCD off, else by
; general-purpose DMA, 64 blocks a V-Blank (B = 0: 256 blocks)
vcopy:      cp 1                            ; (VRAM bank 1 sprite tiles: also into the mirror; in
            jr nz, .nm                      ;   the 8 x 16 mode only there: btlbase.s)
            push af
            ld a, d
            cp $88
            jr nc, .nm0
            ld a, [s16_on]
            and a
            jr nz, .s16
            ld a, [vc_mode]                 ; (uflush.s fld_gfx: 1 the copies only, all of them in
            dec a                           ;   as few V-Blanks as they fit, 2 the mirror only)
            jr z, .nm0
            dec a
            jr z, .mo
            pop af                          ; (the copy first, in its V-Blank, the mirror after it:
            push hl                         ;   made first it took the V-Blank's lines - a V-Blank
            push de                         ;   for each of the field's people at a menu close)
            push bc
            call .nm
            pop bc
            pop de
            pop hl
            jp s16_mir
.s16:       call s16_mir
            pop af
            jp s16_inv
.mo:        pop af
            jp s16_mir
.nm0:       pop af
.nm:        ld [vc_bank], a
            ldh [rVBK], a
            ld a, [lcd_is]
            and a
            jr nz, .dma
            ld c, b                         ; memcpy B * 16 bytes
            ld a, b
            and a
            jr nz, .m
            ld c, 0
.m:         push bc
            ld b, 16
.m1:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .m1
            pop bc
            dec c
            jr nz, .m
            xor a
            ldh [rVBK], a
            ret
.dma:       ld a, b
            ld [vc_left], a
            ld a, [vc_blk]                  ; (black: in the frame's lines too)
            and a
            jp nz, vc_hb
.d1:        push hl
            push de
            call vc_win                     ; (a V-Blank with room for them: water.s)
            pop de
            pop hl
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ld a, [vc_left]
            ld c, 64
            and a
            jr z, .d2                       ; (0 = 256 left)
            cp 64
            jr nc, .d2
            ld c, a
.d2:        ld a, [vc_bank]
            ldh [rVBK], a
            ld a, c
            dec a
            ldh [rHDMA5], a                 ; (general purpose: the CPU waits)
            xor a
            ldh [rVBK], a
            ld a, c                         ; HL, DE += 16 C
            swap a
            ld b, a
            and $F0
            add a, l
            ld l, a
            ld a, b
            and $0F
            adc a, h
            ld h, a
            ld a, c
            swap a
            ld b, a
            and $F0
            add a, e
            ld e, a
            ld a, b
            and $0F
            adc a, d
            ld d, a
            ld a, [vc_left]
            sub c
            ld [vc_left], a
            jr nz, .d1
            ret

; ---- triggers (3A L3A_91C8): trigger tiles $60-$63 / $70-$7C get, in layout order, the next id
; of their type, ORed into the property byte 2 of their metatile copy ($80-$FF: TRIG_O + count)
init_trig:  ld hl, tr_cnt                   ; 32 tile counts + 16 type counts
            ld de, 48
            call memclr
            ld hl, M_LAY
.lp:        ld a, [hl]
            cp $60
            jr c, .nx
            cp $64
            jr c, .tr
            cp $70
            jr c, .nx
            cp $7D
            jr nc, .nx
.tr:        push hl
            sub $60
            ld c, a                         ; C = tile - $60
            ld b, 0
            ld hl, tr_cnt
            add hl, bc
            ld a, [hl]                      ; this tile's count
            inc [hl]
            ld [tr_n], a
            ld hl, TRIG_T
            add hl, bc
            ld e, [hl]                      ; E = type
            ld d, 0
            ld hl, tr_cnt + 32
            add hl, de
            ld a, [hl]                      ; the type's next id
            inc [hl]
            ld [tr_id], a
            ld hl, TRIG_O
            add hl, bc
            ld a, [tr_n]
            add a, [hl]                     ; the metatile copy
            ld e, a
            ld a, c
            cp $1C                          ; treasure chest: opened ones -> $7D (3A/91F7)
            jr nz, .trg
            ld a, [tr_id]
            call tr_open
            jr z, .trg
            pop hl
            ld [hl], $7D
            jr .nx
.trg:       ld d, high(M_P2)
            ld a, [de]
            ld hl, tr_id
            or [hl]
            ld [de], a
            pop hl
            ld [hl], e                      ; the layout points at the copy
.nx:        inc hl
            ld a, h
            cp high(M_LAY) + 4
            jr nz, .lp
            ret

; A = the map's treasure n -> Z if its treasure switch is on (unopened: $6040 + id / 8, + 32
; off world 0; HL = the switch byte, B = its bit)
tr_open:    add a, low(M_TT)
            ld l, a
            ld h, high(M_TT)
            ld a, [hl]
tr_sw:      push af                         ; (A = treasure id)
            and 7
            ld b, a
            ld a, 1
            inc b
.m:         dec b
            jr z, .m1
            add a, a
            jr .m
.m1:        ld b, a
            pop af
            srl a
            srl a
            srl a
            ld c, a
            ld a, [cur_world]
            and a
            ld a, c
            jr z, .w
            add a, $20
.w:         add a, low(GS + $40)
            ld l, a
            ld h, high(GS + $40)
            ld a, [hl]
            and b
            cp b                            ; Z: set
            ret

; ---- movement: a step is one metatile in STEP frames
move:       ld a, [moving]
            and a
            jr nz, .step
            ld a, [g_wait]                  ; (no steps while the party waits for the guest - an
            and a                           ;   entrance, boarding: 3E/C243, fix:E220)
            ret nz
            ld a, [veh_jn]                  ; (the Invincible's jump: its steps, fix:C20E -
            and a                           ;   vehx.s inv_jmove)
            jr z, .nj
            call inv_jmove__f
            dec a
            jp z, .go2
            dec a
            ret nz
.nj:        ld a, [mpad]
            ld b, a
            ld de, $0001                    ; D = dy, E = dx (two's complement)
            bit 4, b
            jr nz, .go
            ld e, $FF
            bit 5, b
            jr nz, .go
            ld de, $FF00
            bit 6, b
            jr nz, .go
            ld d, 1
            bit 7, b
            ret z
.go:        ld a, e
            ld [mdx], a
            ld a, d
            ld [mdy], a
            ld c, 1                         ; facing in FF3's order (R 1, L 2, D 4, U 8)
            bit 4, b
            jr nz, .f
            inc c
            bit 5, b
            jr nz, .f
            ld c, 8
            bit 6, b
            jr nz, .f
            ld c, 4
.f:         ld a, c
            ld [facing], a
            ld a, [px]                      ; target metatile
            add a, e
            ld c, a
            ldh a, [cmask]                  ; ($3F on a map, $FF on a world map)
            and c
            ld e, a
            ld a, [py]
            add a, d
            ld c, a
            ldh a, [cmask]                  ; ($3F on a map, $FF on a world map)
            and c
            ld d, a
            push de
            call npc_block
            pop de
            ret c
            ld a, e                         ; (the party's destination tile: FF3 $68 / $69)
            ld [ppx], a
            ld a, d
            ld [ppy], a
            call map_at
            ld l, a
            ldh a, [is_world]
            and a
            jr nz, .wpass
            ld a, l                         ; a trigger tile (property 1 bit 7): fix:E669
            ld h, high(M_P1)
            bit 7, [hl]
            jr z, .plain
            inc h
            ld a, [hl]                      ; property 2: type (high nibble), id
            ld [act_id], a
            swap a
            and $0F
            jr z, .t0                       ; 0 exit to the previous map
            dec a
            jr z, .t1                       ; 1 exit to the world map
            sub 3
            jr z, .t4                       ; 4 entrance
            dec a
            jr z, .t5                       ; 5 door
            dec a
            jr z, .t6                       ; 6 locked door
            cp $0C - 6
            jr c, .def                      ; 2, 3, 7-B: no trigger
            cp $0F - 6
            ret c                           ; C, D, E impassable
            push de                         ; F: its event, then the tile's own passability
            push hl
            ld a, [act_id]
            and $0F
            call trig_ev
            pop hl
            pop de
            jr .def
.def:       ld a, l
            call passable
            ret c
            jr .go2
.plain:     ld l, a                         ; property 1 bit 6: random battles (fix:E3A6, asked
            ld h, high(M_P1)                ;   before the passability: an impassable tile then
            bit 6, [hl]                     ;   drops the battle, fix:E3E5)
            jr z, .pl
            push hl
            call enc_map
            pop hl
.pl:        ld a, l
            call passable
            jr nc, .go2
            xor a
            ld [act], a
            ret
; world map (fix:C65D): impassable on foot when property 1 bit 0 is set; bit 7 with property 2
; bit 7 clear: an entrance (fix:C1C4: destination 00/8800 / 00/8840 + id); bit 7 with bit 7:
; an event (later); bit 6 random battles (later)
.wpass:     ld h, high(M_P1)
            ld a, [hl]
            push hl
            call veh_step                   ; (vehicles: veh.s)
            pop hl
            ret c
            jr nz, .go2
            ld a, [hl]
            bit 7, a
            jr z, .wb
            inc h
            ld a, [hl]
            bit 7, a
            jr nz, .go2
            ld [act_id], a
            ld a, $90
            jr .ta
.wb:        bit 6, a                        ; random battles (fix:C6F7)
            jr z, .go2
            push de
            push hl
            ld a, CODE10                    ; (vehx.s)
            ld hl, enc_world
            call far_call
            pop hl
            pop de
            jr .go2
.t0:        ld a, $40
            jr .ta
.t1:        ld a, $C0
            jr .ta
.t6:        ld a, [GS + $21]                ; (fix:E6A8: open once unlocked - event switch $0E, set by
            bit 6, a                        ;   a Thief or the Magic Key's event $B2; else impassable)
            ret z
            ld a, $92                       ; (its sound, $12)
            ld [$CC49], a
.t5:        push de                         ; the door shown open (metatile $7E)
            call map_at
            pop de
            ld [hl], $7E
            call q_mt
.t4:        ld a, $80
.ta:        ld [act], a
.go2:       ld hl, GS + $21                 ; (a step: the door unlocked no more, fix:E38B)
            res 6, [hl]
            call g_push
            ld a, 1
            ld [moving], a
            xor a
            ld [mcount], a
            call draw_edge                  ; the line of metatiles entering the view
            ret
.step:      call veh_speed                  ; (3E/CD76: pixels a frame by vehicle)
            ld hl, mcount
            add a, [hl]
            ld [hl], a
            cp STEP
            jr c, .sc
            ld a, [px]                      ; arrived
            ld hl, mdx
            add a, [hl]
            ld c, a
            ldh a, [cmask]                  ; ($3F on a map, $FF on a world map)
            and c
            ld [px], a
            ld a, [py]
            inc hl
            add a, [hl]
            ld c, a
            ldh a, [cmask]                  ; ($3F on a map, $FF on a world map)
            and c
            ld [py], a
            xor a
            ld [moving], a
            ld [mcount], a
            call veh_pon                    ; (a vehicle walked into: now)
            ld a, [act]
            and a
            jr z, .sc
            call act_hold
            jr nz, .sc
            ld a, [act]                     ; (do_act takes the trigger in A)
            jp do_act
.sc:        jp set_scroll

; 3E/C1B0 a world map's entrance stepped onto on foot with the guest's steps queued: held (NZ) until it
; has caught up - into the party's tile (guest.s g_follow) - as FF3 does; in a vehicle the guest is not
; out. (Only from a step, as FF3's check of the player's triggers: an event's entrance goes at once.)
act_hold:   ld a, [act]
            cp $90
            jr nz, .no
            ld a, [ev_on]                   ; (an event's steps: no check of the player's triggers)
            and a
            jr nz, .no
            ld a, [GS + $0F]
            and a
            jp z, g_waits
.no:        xor a
            ret

; NZ while an entrance stepped onto waits for the guest (act_hold set g_wait; g_follow clears it)
act_held:   ld a, [act]
            cp $90
            jr nz, .no
            ld a, [g_wait]
            and a
            ret
.no:        xor a
            ret

; HL = the map stack's entry A (MSTK + 4 A) with WRAM 5 selected, E = the bank before (stk_end)
stk_at:     add a, a
            add a, a
            add a, low(MSTK)
            ld l, a
            ld a, 0
            adc a, high(MSTK)
            ld h, a
            ldh a, [rSVBK]
            ld e, a
            ld a, 5
            ldh [rSVBK], a
            ret
stk_end:    ld a, e
            ldh [rSVBK], a
            ret
; ---- the trigger of the tile just reached (FF3 fix:E26A): $80 entrance: the map, group and
; position pushed, the destination map (entrance id -> M_ENT + 48) at its start; $40 exit:
; back to the pushed map and position; $C0 exit to the world map (the bottom of the stack
; until the world maps are in)
do_act:     ld b, a
            xor a
            ld [act], a
            ld a, b
            cp $20
            jp z, battle_go                 ; (a random battle: act_id = battle id)
            cp $80                          ; (an entrance with the map stack full: ignored, before
            jr nz, .wo                      ;   the wipe - FF3 3F/E299 refuses it below SP $20 and
            ld a, [stk_n]                   ;   goes on with the map)
            cp STK_MAX
            ret nc
.wo:        push bc                         ; (FF3: the screen wiped out before the change)
            call wipe_out0
            pop bc
            xor a
            ld [zlev], a
            ld a, b
            cp $90
            jr z, .went
            cp $80
            jr nz, .exit
            call .push
            jr .ent
.push:      ld a, [stk_n]
            inc a
            ld [stk_n], a
            dec a
            call stk_at
            ld a, [cur_grp]
            ld [hl+], a
            ld a, [cur_map]
            ld [hl+], a
            ld a, [px]
            ld [hl+], a
            ld a, [py]
            ld [hl], a
            jp stk_end
.ent:       ld a, [act_id]
            and $0F
            add a, low(M_ENT + 48)
            ld l, a
            ld h, high(M_ENT + 48)
.dest:      ld a, [hl]
            ld [cur_map], a
            ld a, $FF
            ld [px], a
            jp load_map
.went:      call .push
            call .went2
            ld a, [m_title2]
            ld [m_title], a
            ret
.went2:                      ; from a world map: the map set of world w
            ld a, [cur_grp]                 ;   (0, 1, then 2) and W_ENT + id
            sub 3
            cp 2
            jr c, .wg
            ld a, 2
.wg:        ld [cur_grp], a
            ld a, [act_id]
            and $3F
            add a, low(W_ENT)
            ld l, a
            ld h, high(W_ENT)
            jr .dest
.exit:      ld a, b
            cp $C0
            jr z, .wexit
            ld a, [stk_n]
            and a
            jp z, wp_undo
.pop:       dec a
            ld [stk_n], a
            call stk_at
            ld a, [hl+]
            ld [cur_grp], a
            ld a, [hl+]
            ld [cur_map], a
            ld a, [hl+]
            ld [px], a
            ld a, [hl]
            ld [py], a
            call stk_end
            jp load_map
; $C0 exit to the world map (fix:E2CE): the world map of $6008 at the map exit's place (00/8880
; x, 00/88C0 y by $0730 & $3F), the map stack emptied
.wexit:     xor a
            ld [stk_n], a
            ld [cur_map], a
            ld a, [cur_world]
            add a, 3
            ld [cur_grp], a
            ld a, [map_exit]
            and $3F
            ld l, a
            ld h, $78
            push hl
            ld a, WLD_BANK
            call rd_byte
            ld [px], a
            pop hl
            set 6, l
            ld a, WLD_BANK
            call rd_byte
            ld [py], a
            jp load_map

nes_col:    ld a, [hl+]                     ; [HL++] NES colour -> A = low, D = high (RGB555)
            push hl
            and $3F
            add a, a
            ld l, a
            ld h, 0
            ld de, NES_RGB
            add hl, de
            ld a, [hl+]
            ld d, [hl]
            pop hl
            ret

; FF3's rule (fix:E396 / E51C): property byte 1 of the metatile: bits 0-2 = 3 impassable;
; 1 / 2 a floor level (passable only from the same level or stairs: $A5); 0 stairs (level
; reset); 4-7 bridges. (Triggers, bit 7: passable for now; milestone 2 runs them.)
; A = metatile -> C set if impassable.
passable:   ld l, a
            ld h, high(M_P1)
            ld a, [hl]
            and 7
            jr z, .stairs
            cp 4
            jr nc, .ok
            cp 3
            jr z, .no
            ld b, a
            ld a, [zlev]
            or b
            cp 3
            jr z, .no
            ld [zlev], a
.ok:        and a
            ret
.stairs:    xor a
            ld [zlev], a
            ret
.no:        scf
            ret

; metatile at map (E = x, D = y), 0-63: inside 0-31 from the layout, else the fill metatile
map_at:     ldh a, [is_world]
            and a
            jr nz, .world
            ld a, e
            or d
            and $20
            jr nz, .fill
            ld a, d                         ; HL = M_LAY + y * 32 + x
            and $1F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            or e
            ld l, a
            ld a, h
            add a, high(M_LAY)
            ld h, a
            ld a, [hl]
            ret
.fill:      ld a, [fill_mt]
            ret
.world:     ld a, d                         ; world map (256 x 256 in ROM): bank + y / 64,
            rlca                            ;   $4000 + (y & 63) * 256 + x
            rlca
            and 3
            ld hl, M_ENT
            add a, [hl]
            ld [MBC5_BANKL], a
            ld a, d
            and $3F
            add a, $40
            ld h, a
            ld l, e
            ld a, [hl]
            ret

; the party's map pixel (x 16 + step offset), for the npc sprites
calc_pp:    ld a, [mcount]
            ld c, a
            ld a, [mdx]
            call mulsign
            ld e, a
            ld a, [px]
            ld hl, ppx_pix
            call .one
            ld a, [mdy]
            call mulsign
            ld e, a
            ld a, [py]
.one:       push hl                         ; [HL] = A 16 + E (E signed)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, 0
            bit 7, e
            jr z, .p
            dec d
.p:         add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ret

; ---- scroll: the camera (map pixels) = party * 16 + step offset - (PX0, PY0)
set_scroll: ld a, [mcount]
            ld c, a
            ld a, [mdx]
            call mulsign
            ld b, a
            ld a, [px]
            swap a                          ; px * 16 (mod 256: the BG ring)
            and $F0
            add a, b
            sub PX0
            ldh [scx], a
            ld a, [mdy]
            call mulsign
            ld b, a
            ld a, [py]
            swap a
            and $F0
            add a, b
            sub PY0
            ldh [scy], a
            ret
mulsign:    and a                           ; A = -1 / 0 / 1 -> A = sign * C
            ret z
            bit 7, a
            ld a, c
            ret z
            cpl
            inc a
            ret

; ---- the party sprite (fix:D8D3 / DA2B): frame = facing's offset | (step pixel & 8); on the
; second frame the sprite moves a pixel (left while walking up / down, up otherwise)
make_oam:   ld a, [pl_hide]                 ; (C9: the party hidden)
            bit 7, a
            jr z, .vis
            xor a
            ld [oam_buf], a
            ld [oam_buf + 4], a
            ld [oam_buf + 8], a
            ld [oam_buf + 12], a
            ret
.vis:       call veh_oam
            ret nz
            call spin_face                  ; (3E/D8F7: spinning)
            ld l, a
            ld h, high(M_FACE)
            ld a, [hl]                      ; (M_FACE: $5D00 + facing)
            ld b, a
            ld a, [mcount]
            and 8
            or b
            add a, low(M_FRAME)
            ld e, a
            ld d, high(M_FRAME)
            ld b, PX0 + 8                   ; B = x, C = y (OAM coordinates)
            ld c, PY0 + 16 - 3              ; (3 pixels up as FF3: fix:D8CA)
            ld a, [mcount]
            and 8
            jr z, .pos
            ld a, [mdy]
            and a
            jr z, .up1
            dec b
            jr .pos
.up1:       dec c
.pos:       ld hl, oam_buf
            call .spr                       ; TL
            ld a, c
            add a, 8
            ld c, a
            call .spr                       ; BL
            ld a, b
            add a, 8
            ld b, a
            ld a, c
            sub 8
            ld c, a
            call .spr                       ; TR
            ld a, c
            add a, 8
            ld c, a
            call .spr                       ; BR
            call veh_ph                     ; (walking into a vehicle: veh.s)
            ld a, CODE6                     ; (3E/D9A7: halves behind the BG: wipe.s pl_pri)
            ld hl, pl_pri
            jp far_call
.spr:       ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ret

; ---- metatiles into the BG ring: queued, written in V-Blank (directly while the LCD is off)
; line entering the view at the start of a step (12 metatiles: a margin either side)
draw_edge:  ld a, [mdx]
            and a
            jr z, .vert
            ld b, 6                         ; column px + 6 (right) or px - 6 (left)
            bit 7, a
            jr z, .h1
            ld b, -6
.h1:        ld a, [px]
            add a, b
            ld e, a
            ld a, [py]
            sub 5
            ld d, a
            ld b, 12
.hl:        push bc
            push de
            call q_mt
            pop de
            pop bc
            inc d
            dec b
            jr nz, .hl
            ret
.vert:      ld a, [mdy]
            ld b, 5                         ; row py + 5 (down) or py - 5 (up): the view shows
            bit 7, a                        ;   rows py - 4 .. py + 4
            jr z, .v1
            ld b, -5
.v1:        ld a, [py]
            add a, b
            ld d, a
            ld a, [px]
            sub 5
            ld e, a
            ld b, 12
.vl:        push bc
            push de
            call q_mt
            pop de
            pop bc
            inc e
            dec b
            jr nz, .vl
            ret

; queue metatile (E = x, D = y) (wrapped to 0-63): its ring cell, 4 tiles and palette
q_mt:       ld a, e
            ld c, a
            ldh a, [cmask]                  ; ($3F on a map, $FF on a world map)
            and c
            ld e, a
            ld a, d
            ld c, a
            ldh a, [cmask]                  ; ($3F on a map, $FF on a world map)
            and c
            ld d, a
            push de
            call map_at
            pop de
            ld c, a                         ; C = metatile
            ld a, [q_n]
            cp QMAX
            ret nc                          ; (full: dropped; the queue holds a line)
            add a, a                        ; entry = qbuf + 8 n, q_n set after it is whole (the
            add a, a                        ;   V-Blank's q_flush can come between: counted first,
            add a, a                        ;   it wrote a half-made entry and the whole one was
            ld l, a                         ;   lost past its reset - a cell left from the last map)
            ld h, high(qbuf)
            ld a, e                         ; BG address = $9800 + (y & 15) * 64 + (x & 15) * 2
            and $0F
            add a, a
            ld b, a
            ld a, d
            and 3
            rrca
            rrca
            or b
            ld [hl+], a                     ; low
            ld a, d
            and $0C
            rrca
            rrca
            add a, $98
            ld [hl+], a                     ; high
            ld b, high(M_TL)                ; the four tiles and the palette
            ld a, [bc]
            ld [hl+], a
            inc b
            ld a, [bc]
            ld [hl+], a
            inc b
            ld a, [bc]
            ld [hl+], a
            inc b
            ld a, [bc]
            ld [hl+], a
            inc b
            ld a, [bc]                      ; (ATTR: the NES attribute = CGB palette 0-3)
            and 3
            ld [hl], a
            ld a, l                         ; q_n = (8 n + 6 + 2) / 8 (a flush meanwhile: the
            add a, 2                        ;   entries before it written again, as they were)
            rra
            rrca
            rrca
            ld [q_n], a
            ld a, [q_direct]
            and a
            ret z
            jp q_flush                      ; (LCD off: at once)

; written in V-Blank (or with the LCD off): each entry 4 tiles + 4 attribute cells
q_flush:    ld a, [q_n]
            and a
            ret z
            ld c, a
            ld hl, qbuf
.e:         ldh a, [rLCDC]                  ; (Lot Check: past the V-Blank, each entry at an
            add a, a                        ;   H-Blank's start: VRAM never written while drawing;
            jr nc, .v                       ;   none left over, the queue never full; LCD off: at
            ldh a, [rLY]                    ;   once)
            cp 144
            jr nc, .v
.h0:        ldh a, [rSTAT]
            and 3
            jr z, .h0
.h1:        ldh a, [rSTAT]
            and 3
            jr nz, .h1
.v:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]                     ; TL
            ld [de], a
            inc e
            ld a, [hl+]                     ; TR
            ld [de], a
            ld a, e
            add a, 31
            ld e, a
            jr nc, .n1
            inc d
.n1:        ld a, [hl+]                     ; BL
            ld [de], a
            inc e
            ld a, [hl+]                     ; BR
            ld [de], a
            ld b, [hl]                      ; palette
            inc hl
            ld a, 1
            ldh [rVBK], a
            ld a, b
            ld [de], a
            dec e
            ld [de], a
            ld a, e
            sub 32
            ld e, a
            jr nc, .n2
            dec d
.n2:        ld a, b
            ld [de], a
            inc e
            ld [de], a
            xor a
            ldh [rVBK], a
            inc hl                          ; (entries are 8 bytes)
            dec c
            jr nz, .e
            xor a
            ld [q_n], a
            ret

; the screen wipes (wipe.s, CODE6): out before a map change, in when the new map is drawn
wipe_out0:  ldh a, [is_world]
            ld [wp_split], a
            ld a, CODE6
            ld hl, wipe_out9
            jp far_call
wipe_in0:   ldh a, [is_world]
            ld [wp_split], a
            ld a, CODE6
            ld hl, wipe_in9
            jp far_call
; from the V-Blank / STAT handlers (as snd_frame: the bank written directly, rom_bank put back)
wp_undo:    ld a, [wp_on]                   ; (no change after all: the picture back)
            and a
            ret z
            jr wipe_in0
wp_vbl0:    ld a, CODE6
            ld [$2100], a
            call wp_vbl9
            ld a, [rom_bank]
            ld [$2100], a
            ret
; (the dialogue box's colour and gradient, wp_on = 3: CODE6's handlers call extras.s dg_x through here,
; C = 0 V-Blank / 1 STAT, its answer in C)
dg_tr:      ld a, CODE10
            ld [$2100], a
            call dg_x
            ld a, CODE6
            ld [$2100], a
            ret
wp_stat0:   ld a, CODE6
            ld [$2100], a
            call wp_stat9
            ld b, a
            ld a, [rom_bank]
            ld [$2100], a
            ld a, b
            ret

; ---- banked code (the menus run in CODE1): bank-0 helpers that read another ROM bank restore
; the caller's (code_bank) before returning
; A = bank, HL = routine: call it with that bank in the window
far_call:   ld [fc_bank], a
            ld a, [code_bank]
            push af
            ld a, [fc_bank]
            ld [code_bank], a
            ld [MBC5_BANKL], a
            call .jp
            pop af
            ld [code_bank], a
            ld [MBC5_BANKL], a
            ret
.jp:        jp hl
; GDMA from ROM bank A in the V-Blank (HDMA1-4 and VBK set), C = blocks - 1; the interrupted code's
; bank back (rom_bank: uflush.s ut_vbl9)
dma_romr:   ld [$2100], a
            ld a, c
            ldh [rHDMA5], a
            ld a, [rom_bank]
            ld [$2100], a
            ret
; GDMA from ROM bank A (HDMA1-4 set), C = blocks - 1, the caller's bank back (uflush.s: the
; pictures' tiles straight from ROM)
dma_romb:   ld [MBC5_BANKL], a              ; (the caller has interrupts off)
            ld a, c
            ldh [rHDMA5], a
            ld a, [code_bank]
            ld [MBC5_BANKL], a
            ret
; ---- V-Blank (the handler's end): the menus' work there, in CODE10 (uflush.s uf_vblb: the hidden VRAM
; bank's missing tiles, a background fade's steps); bank switched as snd_frame does (the shadow too)
uf_vbl:     ld hl, uf_vblb
            ldh a, [hufl]
            cp 1
            jr z, cx10
            ld a, [uf_pl]                   ; (uflush.s's plain send: its tiles here too, after the
            and a                           ;   palettes)
            jr nz, cx10
            ld a, [fd_n]
            and a
            ret z
            jr cx10
cx10:       ld a, [rom_bank]
            push af
            ld a, CODE10
            ld [rom_bank], a
            ld [$2100], a
            call .jp
            pop af
            ld [rom_bank], a
            ld [$2100], a
            ret
.jp:        jp hl
rbank:      push af                         ; the caller's bank back (flags kept)
            ld a, [code_bank]
            ld [MBC5_BANKL], a
            pop af
            ret
; A = bank, HL = address -> A = the byte, HL + 1
rd_byte:    ld [MBC5_BANKL], a
            ld a, [hl+]
            jr rbank
; A = bank, HL -> DE, BC bytes
rd_copy:    ld [MBC5_BANKL], a
            call memcpy
            jr rbank
; vcopy from bank vc_src
vcopyx:     push af
            ld a, [vc_src]
            ld [MBC5_BANKL], a
            pop af
            call vcopy
            jr rbank

; ---- helpers
lcd_off:    ldh a, [rLCDC]                  ; (Lot Check: only in V-Blank)
            bit 7, a
            ret z
.w:         ldh a, [rLY]
            cp 144
            jr c, .w
            xor a
            ldh [rLCDC], a
            ret
memclr:     xor a                           ; HL = start, DE = length
            ld [hl+], a
            dec de
            ld a, d
            or e
            jr nz, memclr
            ret
memcpy:     ld a, [hl+]                     ; HL -> DE, BC bytes
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, memcpy
            ret
dma_rom:    ld a, high(oam_buf)
            ldh [rDMA], a
            ld a, 40
.w:         dec a
            jr nz, .w
            ret
dma_end:


section wram, $C000
oam_buf:    ds 160
            ds 96
qbuf:       ds 8 * QMAX                     ; ($C100: page-aligned)
px:         ds 1
py:         ds 1
mdx:        ds 1
mdy:        ds 1
mcount:     ds 1
moving:     ds 1
facing:     ds 1
zlev:       ds 1
q_n:        ds 1
q_direct:   ds 1
pad_old:    ds 1
rom_bank:   ds 1
code_bank:  ds 1
fc_bank:    ds 1
vc_src:     ds 1
m_title:    ds 1
m_title2:   ds 1
pad_new:    ds 1
mpad:       ds 1                            ; the pad as the movement sees it (events: theirs)
lcd_is:     ds 1                            ; 1 once the LCD is on (loads masked)
vc_left:    ds 1
vc_bank:    ds 1
tr_cnt:     ds 48
tr_n:       ds 1
tr_id:      ds 1
act:        ds 1                            ; trigger at the step's end: 0 none, $80 entrance
act_id:     ds 1                            ;   (id), $40 previous map, $C0 world map
stk_n:      ds 1                            ; map stack: entries of group, map, x, y
pal_sh:     ds 128
cur_map:    ds 1
cur_grp:    ds 1
fill_mt:    ds 1
map_exit:   ds 1                            ; FF3 $0730 (map properties byte 11, event $F9)

section hram, $FF80
hram_dma:   ds 10
vbl_flag:   ds 1
vbl_cnt:    ds 1
pal_dirty:  ds 1
cmask:      ds 1
is_world:   ds 1
pad:        ds 1
scx:        ds 1
scy:        ds 1
hram_dma16: ds 10
s16_eh:     ds 2                            ; (the 8 x 16 mode: the effect's sum, the party's pairs)
s16_pp:     ds 1
s16_fc:     ds 1
s16_np:     ds 1
s16_on:     ds 1                            ; (HRAM: read by the V-Blank in any WRAM bank)
s16_lock:   ds 1
s16_lo:     ds 1
s16_hi:     ds 1
s16_n:      ds 1
s16_front:  ds 1
hrx:        ds 1                            ; (the encounter transition: the line tables' page)
wa_t:       ds 1                            ; (water.s: the frame count, the list under way,
wa_lo:      ds 1                            ;   its bank, the full step drawn)
wa_hi:      ds 1
wa_bk:      ds 1
wa_ok:      ds 1
msg_skp:    ds 1                            ; (btlmsg.s: a message not shown: its wait too)
gr_held:    ds 1                            ; (ui.s: the menus' gradient paused while the screen is black)
hufl:       ds 1                            ; (uflush: bit 0 a pool tile marked since the hidden bank
                                            ;   was full, bit 1 a send running; the last free HRAM byte:
                                            ;   Z_, FF3's $18-$5F, from $FFB0)
; the place the main menu names (mm.s): a map's title, kept through the maps with none (a town's shops,
; inns: FF3 titles only the town) - stored + 1, 0 none (a world map; boot)
section bank 0, $3E6C
mp_set:     ld [m_title2], a
            cp $FF
            ret z
            jr mp_w
mp_wc:      ld a, $FF
            ldh [cmask], a
mp_w:       inc a
            ld [m_place], a
            ret
section wram, $C393
m_place:    ds 1
section wram, $C3E5
pt_hold:    ds 1
; (load_map .gfx, a load during play) the screen black, and its tile copies by H-Blank DMA too (main.s
; vcopy, vc_blk): through the V-Blanks alone they left four frames idle after every battle
section bank 0, $3EF8
lm_blk:     ld a, 1
            ld [vc_blk], a
            jp pal_black
