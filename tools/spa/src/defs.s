; ---- Sonic Pocket Adventure for Game Boy Color: shared constants (the player RAM: see plr.s)

PL         = $C400
P_STATE    = PL + $00              ; the state routine (2)
P_FL       = PL + $0B              ; bit 1 in the air, 2 small (rolling / crouching), 3 rebound,
                                   ;   4 pushing a wall, 5 shield, 6 invincible, 7 X locked
P_FL2      = PL + $0C
P_ANG      = PL + $10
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
P_HURT     = PL + $48
P_MOVE     = PL + $49              ; 0 normal, 1 standing, 2 / 3 balancing, 4 pushing, 6 skidding
P_FRM      = PL + $4A
P_FRT      = PL + $4B

T_SPDASH   = T_OBJPAL + $40        ; SpindashSpeed (9 words)


HB_STAND   = $939E                 ; the player's boxes (original addresses $39xxxx)
HB_ROLL    = $93A4
HB_SPDASH  = $93AA
HB_SPATK   = $93B0
HB_CROUCH  = $93B6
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
SC_LATE    = 60                    ; (view.s sc_late: lines a step may defer from here on)
RH         = 27                    ;   the camera's cell - RM), a margin of RM cells round the screen
RM         = 4                     ;   (a line may come up to RM - 1 steps late when a step runs long)
SLOT_REF   = $D400
MAPT       = $C800                 ; the BG map's mirror (view.s): tiles, attributes (bit 4: counted)
MAPA       = $CC00
OBJS       = $D100
NOBJ       = 28
