; ---- Sonic Pocket Adventure for Game Boy Color: shared constants (the player RAM: see plr.s)

PL         = $C400
P_STATE    = PL + $00              ; the state routine (2)
P_FL       = PL + $0B              ; bit 1 in the air, 2 small (rolling / crouching), 3 rebound,
                                   ;   4 pushing a wall, 5 shield, 6 invincible, 7 X locked
P_FL2      = PL + $0C
P_ANG      = PL + $10
P_CNT      = PL + $0D              ; Param: a scene's count
P_XS       = PL + $11
P_X        = PL + $12
P_SF       = PL + $14              ; sprite flags: bit 7 facing left, bit 6 upside down
P_YS       = PL + $15
P_Y        = PL + $16
P_GSP      = PL + $18
P_XSP      = PL + $1A
P_YSP      = PL + $1C
P_ANI      = PL + $1E              ; animation script (2; $FFFF: the angled frames)
P_ANT      = PL + $22              ; its timer (high byte: frames)
P_PLANE    = PL + $29
P_BOX      = PL + $4C              ; hit box: 0 standing, 1 rolling, 2 spindash, 3 crouching
P_BODY     = PL + $2E              ; the body / attack boxes (original addresses, 4 bytes)
P_ATK      = PL + $32
P_INV      = PL + $3E              ; invulnerability (word)
P_INV2     = PL + $3C              ; (the path type 3's spark count)
EXPLODE    = $39F768               ; AniScr_39F768: the explosion
P_HW       = PL + $36
P_HH       = PL + $37
P_PX       = PL + $38              ; position at the end of the last frame (2 + 2)
P_PY       = PL + $3A
P_3C       = PL + $3C
P_40       = PL + $40              ; the platform stood on (object address) and its X, Y
P_42       = PL + $42
P_44       = PL + $44
P_SHOES    = PL + $46
P_BLK      = PL + $47              ; steps he is shown every other step (a hit's end; the power-up's: objcc.s pw_main)
P_HURT     = PL + $48
P_MOVE     = PL + $49              ; 0 normal, 1 standing, 2 / 3 balancing, 4 pushing, 6 skidding
P_FRM      = PL + $4A
P_FRT      = PL + $4B
SUP_ON     = PL + $4D              ; Super Sonic (plr.s sup_*): 0 no, 1 turning Super, 2 Super
SUP_T      = PL + $4E              ;   turning: its step (Boss6_SupBits' index); Super: steps to the next ring off
SUP_PS     = PL + $4F              ;   the OBJ palettes 0-3 set shown (0 Sonic's, 1 / 2 Super's: bgc.s SUP_PALS)
sup_jf     = $C2FF                 ;   2 the jump's first step, 1 jumping (S2's jumping flag), 0 not (hb_set0 / hb_small)

T_SPDASH   = T_OBJPAL + $40        ; SpindashSpeed (9 words)


HB_STAND   = $939E                 ; the player's boxes (original addresses $39xxxx)
HB_ROLL    = $93A4
HB_SPDASH  = $93AA
HB_SPATK   = $93B0
HB_CROUCH  = $93B6
p29_x      = $DFFC                          ; (WRAM 4's scratch, within one object's run)
p29_n      = $DFFE
OBJB       = 8                     ; the object programs' bank (objs.s)
HUD_TOP    = 32                    ; (the HUD's lines: sprites over the foreground, view.s stat_isr)
HUD_BOT    = 128
HBC        = $C700                 ; the hit box cache (obj2.s hb_box): 16 x 8 bytes
HBL        = $C540                 ; the box lists' radii (obj2.s hb_rad): 12 sets x 2 x 8 bytes, one page
HB_NOKEEP  = 4                     ; (hb_keep: no entry kept)
HUDOAM     = $C000                 ; the HUD's OAM entries: the first of the OAM shadow (ospr.s hud_go)
HUDB       = $C170                 ; the HUD's requests as shown (8 bytes each, as SPRQ)
HUD_N      = 10
HUDQ       = $C2A0                 ; the HUD's requests this step
AN_CMD     = $C4D0                 ; (obj2.s an_fill: the script command's first 8 bytes)
CK8        = $C380                 ; (coll.s c_line: 16 tiles' collision lines, 8 bytes each)
RW         = 29                    ; the drawn region: columns cx .. cx + 28, rows cy .. cy + 26 (cx, cy:
SC_DEF     = 1                     ; (view.s sc_late: the lines a long step may leave for the next)
RQ_N       = 11                    ; ring.s redo4: the queue of squares to draw again
RA_LATE    = 16                    ; ring.s ring_anim: the second frame's line from which the rings' next frame waits
SC_LN      = 32                    ; (view.s sc_late: the lines of the frame a region's line takes to draw,
SC_RES     = 50                    ;   and those kept for what follows it in the step)
SC_BO      = 50                    ; (and with the boss's map made after it: main.s bo_step)
RH         = 27                    ;   the camera's cell - RM), a margin of RM cells round the screen
RM         = 4                     ;   (the map shows up to two frames after it is drawn: view.s map_copy)
SLOT_REF   = $D400
MAPT       = $C800                 ; the BG map's mirror (view.s): tiles, attributes (bit 4: counted)
MAPA       = $CC00
OBJS       = $D100
NOBJ       = 28
OAMBUF     = $C000                 ; the OAM shadow (spr.s)
RS_PIC     = $DDB8                 ; (WRAM 2) the act results' pictures drawn (res.s, objs.s)
OAMMID     = $DE00                 ; (WRAM 2) the OAM of the picture between two steps (main.s pres_mid)
; the boss compositor (bow.s, WRAM 7; boss.s): code, the level's boss directory (a copy of the level
; header's $4F00), its variables and buffers
BOW        = $D340                 ; (code, up to $540 bytes; the sound driver's RAM ends at $D33A)
BOW_BUILD  = BOW
BOW_VBL    = BOW + 3
BOW_TUP    = BOW + 6
BW_DIR     = $D880
D_W        = BW_DIR + $01
D_H        = BW_DIR + $02
D_CW       = BW_DIR + $03
D_CH       = BW_DIR + $04
D_A        = BW_DIR + $05
D_C        = BW_DIR + $06
D_K        = BW_DIR + $07
D_NP       = BW_DIR + $08
D_PQQ      = BW_DIR + $09          ; more pictures (Last Utopia's boss turning, boss.py 'pics'): the parts a bank (0:
D_PSZ      = BW_DIR + $0A          ;   none), a part's size / 16; the first bank: D_PQB
D_PQB      = BW_DIR + $C0
D_NMAX     = BW_DIR + $0C          ; the most cells holding boss pixels at any offset (the VRAM slots kept)
D_FR       = BW_DIR + $0D          ; the map's frames (the plane's propeller; else 1)
D_NSQ      = BW_DIR + $0E          ; the tiles of a sequence in ROM (boss.py 'tq')
D_SHR      = BW_DIR + $0F          ; bit 0: the mirror image made of the same tiles, turned; bit 1: D_AE at the
D_MIR      = BW_DIR + $C1          ;   mirrored arena cells now (D_MIR on: a word)
D_PAL      = BW_DIR + $10
D_DEAD     = BW_DIR + $50
D_ST       = BW_DIR + $90          ; (bank, address) records: the blocks (cell lists) by 8 flip + sx
D_GC       = BW_DIR + $C0          ; (bank, address) an arena of several colours (boss.py): the table of the arena
D_GCF      = BW_DIR + $C3          ;   cells' places for each boss palette and class (6 x 8 x 3: 'ae P_z'; its classes'
                                   ;   colours 16 bytes before it); D_GCF 1: on (D_AE: each palette's error table)
D_GR       = BW_DIR + $C6          ;   the area's grid of arena cell numbers
D_AE       = BW_DIR + $C9          ;   the arena cells in each boss palette (NP, up to 6)
D_SLOT     = BW_DIR + $E1          ; (made by boss.s bo_init) the first tile slot (two sets of NMAX: a step's
D_VRAM     = BW_DIR + $E4          ;   tiles go to the one not shown), the sets' places in VRAM bank 1
D_VR1      = BW_DIR + $E6
D_GX0      = BW_DIR + $E8          ; the grid's first cell (level cells; Y from the top), its size
D_GY0      = BW_DIR + $EA
D_GW       = BW_DIR + $EC
D_GH       = BW_DIR + $ED
D_GWH      = BW_DIR + $EE          ; (GW's high byte)
D_TQB      = BW_DIR + $E2          ; the first bank of the tiles in ROM (boss.py 'tq'), the sequences a bank
D_TQQ      = BW_DIR + $E3
D_NUM      = BW_DIR + $EF          ; (an arena of several colours: its cells; then one plain cell per class; else: the
D_ALTF     = BW_DIR + $3F          ; (NP 5)   first arena cell a cell of palette 0 takes palette 1 over, $FF none; D_ALTF the
                                   ;   one that is all palette 1's colour 0: boss.py ALT, bow.s, res.s bw_alt)
BW_V       = BW_DIR + $F0
bw_req     = BW_V + $00            ; the boss's map shown (boss.s)
bw_flip    = BW_V + $01            ; its mirroring (0 / 1), then its map's origin (level pixels,
bw_mx      = BW_V + $02            ;   Y from the top)
bw_my      = BW_V + $04
bw_last    = BW_V + $06            ; (7: flip, mx, my, dc0, dr0 as last built)
bw_np      = BW_V + $0D            ; the records in the list (the mirror's cells swapped for the boss's)
bw_set     = BW_V + $0E            ; the slot set of the tiles last made
bw_pal     = BW_V + $0F
bw_sx      = BW_V + $10
bw_sy      = BW_V + $11
bw_cx0     = BW_V + $12
bw_cy0     = BW_V + $14
bw_stb     = BW_V + $16            ; the block's bank, the list's address (first the block's)
bw_rp      = BW_V + $17
bw_nt      = BW_V + $19            ; the tiles made (in BW_BUF, to upload)
bw_clip    = BW_V + $1A            ; not all of the map's cells are inside the drawn region
bw_tq      = BW_V + $1B            ; (boss.s bo_pre) the step's tiles in ROM (boss.py 'tq'): bank (256 +), address
bw_gr      = BW_V + $1E            ; the map's place in the grid; bw_gok: all of it inside the grid
bw_gok     = BW_V + $20
bw_ca      = BW_V + $21            ; the cells in the drawn region's inner part: columns [ca, cb), rows [ra, rb)
bw_cb      = BW_V + $22
bw_ra      = BW_V + $23
bw_rb      = BW_V + $24
bw_fo      = BW_V + $25            ; (boss.s bo_pre) the step's tiles in ROM: their address - BW_BUF
bw_c0v     = BW_V + $2E            ; (boss.s bo_rwb) each boss palette's colour 0 at the top rows (words; bit 15: none)
rw_cur     = $DAD8                 ; (boss.s bo_rwb) each boss palette's colour 0 class as the rows go (6; after BW_L0)
BW_AP      = $DADE                 ; (bow.s) the arena cells' places for each boss palette now (18: D_AE, or 'ae P_z')
BW_Z       = $DAF0                 ; (bow.s bw_cnt) the boss palettes with cells in the row counted (0; $FF none; 6)
BW_AC      = $DAA4                 ; (bow.s bw_cnt) the row's wrong pixels for each palette and class (48; BW_L0's
                                   ;   end: NMAX 45 at most with an arena of several colours)
bw_rs      = BW_V + $3E            ; the set of row colours shown (bw_set at the flip: bow.s bw_vbl)
bw_cr      = BW_V + $3F            ; (bow.s bw_build) the record's cell row
BW_CC      = BW_V + $70            ; (bow.s bw_cc) the arena's main colours (8 words: D_GC - 16)
BW_LC      = BW_AC                 ; (boss.s bo_lpal) a line's 3 colours as set by a palette list (scratch: bw_cnt's,
                                   ;   not in use while the objects run; it was BW_V + $28, over bw_rr / bw_rs0)
BW_PC      = $DC00                 ; the boss's palettes as uploaded (D_PAL / D_DEAD, lines changed by lists; 8 NP;
                                   ;   after the sound's log SLOG, $DB00-$DBFF)
BW_RC      = $DC30                 ; (bow.s bw_cnt) the class of the arena colour each boss palette's colour 0 needs,
                                   ;   per cell row (7 x 6; $FF none counted yet), as counted last (kept from step to step);
                                   ;   bit 4: the palette has cells in the row this step (bow.s bw_build, boss.s bo_rwb)
BW_RT      = D_PAL + 48            ; (boss.s bo_pre) each of the map's 7 cell rows' place in BW_RC (low bytes): kept by
                                   ;   the level's cell row mod 7, so a class stays with the arena row it was counted
                                   ;   over as the boss moves (D_PAL's last 16 bytes: NP 6 at most with several colours)
BW_LATE    = 100                   ; (bow.s bw_build) up to this line of a step's second frame the picture is left out
BW_LAT1    = 80                   ;   and from this line of its first
bw_ly      = BW_V + $3A            ; (boss.s bo_pre) the map's cell row (low byte) a step ago ($FF: none)
BW_APK     = $DC5A                 ; (bow.s bw_ap) the class each boss palette's BW_AP entry is for (6; $FF none)
bw_rr      = BW_V + $2B            ; (bow.s bw_build) the cell row whose classes are counted this step
bw_rcb     = BW_V + $27            ; (bow.s bw_nr) the row's place in BW_RC (low byte)
bw_rs0     = BW_V + $2C            ; (bow.s bw_nr) the row's first record (after its row byte)
BW_RS      = $DF30                 ; (boss.s bo_rwb) two sets of row colours (90 bytes each; after BW_BUF: NMAX 45 at
                                   ;   most with an arena of several colours)
D_OWN      = BW_DIR + $DB          ; each boss palette's NGPC palette slot (16 + its plane-1 line)
BW_LP      = BW_V + $40            ; the level's palettes K-7 (64)
BW_LP1     = BW_RC                 ;   (their place without an arena of several colours: NP 6 at most)
BW_L0      = BW_V + $80            ; the mirror's entries under the boss (4 bytes a cell: place, attribute,
                                   ;   tile; up to 58), with an arena of several colours; else from BW_L1 on, up to 79
BW_L1      = BW_V + $40            ;   (over rw_cur, BW_AP: not used then; bow.s bw_lst, bw_aps patched: boss.s bo_init)
BW_MB      = $DAF6                 ; (bow.s) the tiles made in BW_BUF (merged with the arena): a bit by record (8)
bw_nm      = $DAFE                 ; (bow.s) their count
bw_tqd     = $DAFF                 ; (boss.s bw_tup) the ROM part of the step's tiles up
BW_SK      = $DFE4                 ; (res.s bw_skc) the records left as the level's cells (24, then $FF), the list's place
BW_SKP     = $DFFD                 ;   (low), the slots' first tile, the next one's tile (without several colours:
BW_SKB     = $DFFE                 ;   the records of palette 0 that take palette 1, bw_alt)
BW_SKN     = $DFFF
BW_BUF     = $DC60                 ; the boss's tiles merged with the arena (16 bytes a cell: up to 56)
; the interrupts' routines in RAM (main.s $40, $48; scr.s vec_init, hc_sw: a screen's per-line palettes)
stat_vec   = $C0A4                 ; the LCD STAT interrupt's routine: 12 bytes (jp stat_isr; hc_ent)
vbl_vec    = $FF9B                 ; the V-Blank's: jp vbl_isr / the program's (3 bytes of HRAM)
RS_EV      = $D640                 ; (WRAM 2, res.s) the act results' line events (24 bytes each; bgc.s fd_step)
fd_lv      = $FFFC                 ; the fade after an act: its step (0-15), its delay, bit 7 on / bit 0 the palettes
fd_t       = $FFFD                 ;   to read / bit 1 the darkened ones to write in the step's V-Blank (bgc.s fd_*)
fd_f       = $FFFE
rs_mc      = $FFEF                 ; 1: map copies in the V-Blank in the middle of a step too (res.s, main.s)
sv_py      = $FF9E                 ; GetSavedPlrPos's Y (2): the player's place before its stage (plr.s plr_frame)
hc_sv      = $FF8F                 ; (the WRAM bank an H-Blank piece interrupted)
hc_sf      = $FFDF                 ; the frame's sound still to run (scr.s hc_stub)
rw_k       = $FF9A                 ; the per-row colour 0 (boss.s bo_rwb, view.s rw_ev): 1, the line interrupt is a row's
rw_ln      = $FF8F                 ;   the next row's interrupt line (0: none; hc_sv's byte, screens only)
fx_lyc     = $FFDF                 ;   the line interrupt's fixed next line (HUD_TOP, 72, HUD_BOT; hc_sf's byte)
rw_p       = $FFE6                 ;   the next row's changes (2; vh_t's bytes)
vh_t       = $FFE6                 ; (scr.s vhdma: a transfer's bytes, 2)
sv_v0      = $FFEE                 ; (scr.s scr_lon: the variant a load shows first; then 0)
SPRQ       = $DF00          ; (obj.s) (WRAM 4) the step's sprite requests: sprite (2), x (2), y (2), flags,
SPRQ_MAX   = 30             ;   palette (8 bytes)
hud_tr     = $FFCE                 ; (objs.s hud_trd) the time red now
hud_tp     = $FFCF                 ;   the time past 9:00 with Time Over on
; the save (save.s): cart RAM's copies A and B, their fields
SV_A       = $A000
SV_B       = $B000
SV_CLR     = $04                   ; ClearedLevel (0 none)
SV_NXT     = $05                   ; byte_6A63: CONTINUE's level ($FF: no CONTINUE)
SV_EMR     = $06                   ; EmeraldMask
SV_DIF     = $07                   ; DifficultyOpt, LifeCntOption, AutoPwrOffOpt, TimeOverOption
SV_LIV     = $08
SV_APO     = $09
SV_TMO     = $0A
SV_SEEN    = $0B                   ; byte_6AE9: endings (bits 0, 1), sound test, special stage (2, 3)
SV_NAME    = $10                   ; byte_6AD6: the player's name (16)
SV_TT      = $20                   ; TrialTimes_TT, _Adv: 14 x 4 each (BCD)
SV_ADV     = $58
SV_PUZ     = $100                  ; PuzzleMemory (96), the finished boards, pictures (a bit clear each: byte_6B4B,
                                   ;   DonePuzzleMask)
SV_TOP     = $200                  ; the five best of each act and trial: 140 x (name 16, time 4)
SV_LEN     = $0D00                 ; (all of it: the sum after)
; the player's states of k5_plr from 16 on (utopia.s)
K6P_GRAB   = 16                     ; the player's states (k5_plr goes on here): Plr_GrabbedInit, LUGrabbed,
K6P_THROW  = 18                     ;   ThrownStart, ThrownFly
K6P_GA     = 23                     ;   Gigantic Angel 2's opening (utopia.s k6g_plr): 23-32
K6P_CS     = 40                     ;   Chaotic Space (chaos.s cs_plr)
K6P_LU     = 20                     ;   the opening: LUWaitStart, LURunIn, LUSlowDown
; Chaotic Space (chaos.s), WRAM 7: its code (at the compositor's place), the line interrupts' records
CS_RAM     = $D360
CS_EV      = $DD00
CS_RNX     = CS_RAM + 28              ; (cs_rnx0 in it: checked by build.py)
; Chaotic Space's end (csend.s, chaos.s ce_build)
RED_ID     = $15D                   ; (the explosions' second palette)
CE_LF      = $D600                  ; (WRAM 2) the entries before the objects' sprites: a count, then y, y between, x
CE_LB      = $D680                  ;   between, x, tile, attributes; those after them
CE_TUP     = $D3A0                  ; (WRAM 7: chaos.s's own code before it)
CE_SP      = $D760
CE_LT      = $D768
ce_bk      = $D770
ce_nf      = $D771
ce_ne      = $D772
ce_ea      = $D773
ce_ti      = $D775
CE_SEG     = $D780                  ; (up to 7 of 8 bytes)
CE_BUF     = $D460
CE_LST     = $D6E0
CE_SET0    = 160
CE_SET1    = 208
gm_top     = $CF8B                 ; (troom.s's TMV + 11) the trial just over: its time's place among the act's five best (5: none)
; Cosmic Casino's slot machines (slot.s; WRAM 1, the cells' table's end):
SLM_TAB    = $DFC8                 ; the windows' cells now (27 words; 2 x SLOT_N's low byte: ring.s)
SLM_F      = $DFC7                 ; the windows to be drawn again
SLM_R      = $DFBE                 ; the row codes: window 1's rows from the top, window 2's, 3's
SLM_X      = $DFBC                 ; the machine's windows: the first cell's column, row
SLM_Y      = $DFBA
SLM_I      = $DFAE                 ; the six symbols' first cells (words)
; regpal.s, the palettes by region (WRAM 6)
RG_CUR     = $DDA8                 ; the palette number each hardware palette holds (8)
RG_DUE     = $DDB0                 ; those whose colours are due (a bit each)
RG_SX      = $DDB1                 ; the camera's square last looked at
RG_SY      = $DDB2
RG_PN      = $DDB3                 ; each cycle's palette number now (4)
RG_H       = $DDB7

; the link cable (link.s, duel.s)
lk_on      = $C0CB                 ; its interrupt (rIE's bit: 4 the clock's side, 8 the other's; 0 off); bit 7: a duel's
                                   ;   player on this console is Tails
