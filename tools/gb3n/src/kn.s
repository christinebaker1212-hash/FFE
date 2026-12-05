; ---- kn.s (bank CODE15): the hidden codes, as FF1's [37, 45] (owner, 2026-12-02: FF3 was missing the
; two cheat codes). Both are listed for Lot Check (docs/gb-release-checks.md 4.3).
; - The Konami Code (Up Up Down Down Left Right Left Right B A) on the Order screen marks the file
;   (KN_MARK in FF3's unused save byte $6015): Config's Game page then shows the EXP / Gil / Capacity
;   multipliers (Normal, 2X, 4X, 8X, 12X). (No LCD colour row: owner, 2026-12-02.)
; - The Sound Test code (songs 1 9 9 2 1 1 2 4 played in a row: bst.s sc_feed) arms sc_arm; the next save
;   loaded, a file or the suspend point, gets SC_MARK and KN_MARK (sc_apply): the multipliers go to 128X,
;   No Encounters appears, and the main menu's Save works on every map, the exact place kept with the file
;   (kn_plsave / kn_plload: cart RAM bank 0 $B800 + $100 file).
; (KN_*, SC_*: main.s, assembled before this bank)
KN_PL      = $B800              ; the places: $5A, the file's check byte ($601A), sus_pos's blocks, the
KN_PLN     = 2 + 7 + 4 * STK_MAX + 1 ;   complement of the sum of the first KN_PLN - 1 bytes

; the Order screen's keys (mm.s mn_pick while the command is Order): m_new as the screen should act on
; it - the B after the eight directions held back (else it would leave), the A that ends the code used up
KN_SEQ:     db $40, $40, $80, $80, $20, $10, $20, $10, $02, $01
kn_feed:    ld a, [m_new]
            and a
            ret z
            ld b, a
            ld a, [kn_st]
            ld e, a
            ld d, 0
            ld hl, KN_SEQ
            add hl, de
            ld a, b
            cp [hl]
            jr nz, .miss
            inc e
            ld a, e
            ld [kn_st], a
            cp 9
            jr z, .hold
            cp 10
            ret nz
            xor a
            ld [kn_st], a
            ld a, $A5
            ld [KN_MARK], a
            ld a, $A3                       ; (FF3's magic sound: the code taken)
            ld [S49], a
.hold:      xor a
            ld [m_new], a
            ret
.miss:      ld a, b                         ; (a key off the code: from the start; an Up begins
            cp $40                          ;   it again)
            ld a, 0
            jr nz, .z
            inc a
.z:         ld [kn_st], a
            ret

; the Sound Test code played: the save just loaded (a file: save.s svx_load; the suspend point: title.s
; sus_load) gets both marks
sc_apply:   ld a, [sc_arm]
            cp $5A
            ret nz
            xor a
            ld [sc_arm], a
            ld a, $A5
            ld [KN_MARK], a
            ld a, $5A
            ld [SC_MARK], a
            ret

; Save (save.s svx_save, file mgm_t just written): on a Sound Test file the place with it, else none
kn_plsave:  call kn_plhl
            ld a, $0A
            ld [$0000], a
            xor a
            ld [$4000], a
            ld a, [SC_MARK]
            cp $5A
            jr z, .w
            xor a                           ; (no place: the file loads at its world map, as FF3)
            ld [hl], a
            jr kn_ramoff
.w:         push hl
            ld a, $5A
            ld [hl+], a
            ld a, [GS + $1A]
            ld [hl+], a
            ld d, h
            ld e, l
            ldh a, [rSVBK]                  ; (the map stack: WRAM 5)
            push af
            ld a, 5
            ldh [rSVBK], a
            ld hl, KN_POS
.p:         ld a, [hl+]
            and a
            jr z, .pd
            ld c, a
            ld a, [hl+]
            push hl
            ld h, [hl]
            ld l, a
.pc:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .pc
            pop hl
            inc hl
            jr .p
.pd:
            pop af
            ldh [rSVBK], a
            pop hl
            call kn_plsum
            cpl
            ld [hl], a
kn_ramoff:  xor a
            ld [$0000], a
            ret
; HL = the place of file mgm_t
kn_plhl:    ld l, 0                         ; ($100 a file: the map stack's 45 entries)
            ld a, [mgm_t]
            add a, high(KN_PL)
            ld h, a
            ret
; HL = a place: A = the sum of its first KN_PLN - 1 bytes, HL at the last
kn_plsum:   ld b, KN_PLN - 1
            ld c, 0
.s:         ld a, [hl+]
            add a, c
            ld c, a
            dec b
            jr nz, .s
            ld a, c
            ret

; a file just loaded (save.s svx_load; file mgm_t): on a Sound Test file whose place matches the file,
; the place restored and kn_plc = 1 (title.s tl_flow -> main.s: the map at that place, as a suspend point)
kn_plload:  xor a
            ld [kn_plc], a
            ld a, [SC_MARK]
            cp $5A
            ret nz
            call kn_plhl
            ld a, $0A
            ld [$0000], a
            xor a
            ld [$4000], a
            ld a, [hl+]
            cp $5A
            jr nz, kn_ramoff
            ld a, [GS + $1A]                ; (the file it was saved with: a later save without the
            cp [hl]                         ;   code over the file drops it)
            jr nz, kn_ramoff
            dec hl
            push hl
            call kn_plsum
            add a, [hl]
            pop hl
            inc a
            jr nz, kn_ramoff
            inc hl
            inc hl
            ld d, h
            ld e, l
            ldh a, [rSVBK]                  ; (the map stack: WRAM 5)
            push af
            ld a, 5
            ldh [rSVBK], a
            ld hl, KN_POS
.p:         ld a, [hl+]
            and a
            jr z, .pd
            ld c, a
            ld a, [hl+]
            push hl
            ld h, [hl]
            ld l, a
.pc:        ld a, [de]
            inc de
            ld [hl+], a
            dec c
            jr nz, .pc
            pop hl
            inc hl
            jr .p
.pd:
            pop af
            ldh [rSVBK], a
            ld a, 1
            ld [kn_plc], a
            call kn_ramoff
            jp mp_find                      ; (the main menu's place for it)

; m_place (main.s mp_set) for a save loaded straight into its map - a suspend point (title.s sus_load) or a
; Sound Test file's place (kn_plload): walking in had kept the last titled map's name through the untitled
; ones (a dungeon's lower floors, a town's shops); a load has none, and the main menu showed no place. So:
; the map's own title, else the nearest titled map below it in the map stack; a world map below it ends
; the search (none: as FF3 coming from it). The map itself is loaded after this: mp_set keeps the value
; over an untitled map, replaces it with a titled one's.
mp_find:    xor a
            ld [m_place], a
            ld a, [cur_grp]
            ld b, a
            ld a, [cur_map]
            ld c, a
            ld a, [stk_n]
.l:         push af
            call .t
            jr c, .x                        ; (a world map)
            cp $FF
            jr nz, .y
            pop af
            and a
            ret z
            dec a                           ; the stack's entry A: group, map
            push af
            call stk_at
            ld a, [hl+]
            ld b, a
            ld c, [hl]
            call stk_end
            pop af
            jr .l
.y:         inc a
            ld [m_place], a
.x:         pop af
            ret
; group B, map C: A = its title (bank MT_BANK + group, $4000 + 64 map + 8); carry for a world map
.t:         ld a, b
            cp 3
            ccf
            ret c
            add a, MT_BANK
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            set 3, l
            ld e, a
            ld a, h
            add a, $40
            ld h, a
            ld a, e
            call rd_byte
            and a                           ; (no carry)
            ret

; the place: as selmenu.s sus_pos (group, map, x, y, facing, world, the map stack: that table is in CODE1)
KN_POS:     db 1
            dw cur_grp
            db 1
            dw cur_map
            db 1
            dw px
            db 1
            dw py
            db 1
            dw facing
            db 1
            dw cur_world
            db 1
            dw stk_n
            db 4 * STK_MAX                  ; (WRAM 5: the copies select it)
            dw MSTK
            db 0

section wram, $C0D4                         ; (free: after equip.s's T74 $C0A0-$C0D3, before $C0D8)
kn_st:      ds 1                            ; the Konami Code: keys matched
sc_arm:     ds 1                            ; $5A: the Sound Test code played, for the next save loaded
sc_q:       ds 1                            ; the Sound Test code: songs matched
kn_plc:     ds 1                            ; 1: the file just loaded brought its place
