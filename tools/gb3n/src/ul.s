; ---- ul.s (bank CODE14): FF1's 1-pixel black outline around the members' pictures in the menus
; (owner, 2026-11-28: as tools/gbn/src/ul.s; our own code). A picture is a 2 x 3 sprite block (ui.s
; u_pic: OAM entries 6 m, tiles U_PIC + 6 m, its job's tiles CHGFX_BANK $4000 + $2A0 job, kept per
; slot in UL_JOB by u_mjob). The outline is drawn in the background under it: every window-fill
; pixel (colour 2) that touches a sprite pixel above, below, left or right (not diagonally: rounded
; corners) takes colour 0, the windows' near-black (a quarter of their colour). The cells it touches
; get pool tiles of their own (copies of what was there, the outline added; the cells' tiles kept in
; UL_CELL to be put back), taken from the top of the pool among the slots the canvas does not use.
; Run from u_flush and u_cut (ui.s, both copies) before the pool and the canvas go to VRAM: the old
; outline's cells first put back (where the canvas still shows them), then the pictures shown now.
; WRAM 7 (the pool's bank): its work buffers above the pool; UL_USED / UL_FIX in u_cut's tables,
; which u_cut sets up after this.

ul_n       = $DEB4              ; cells taken
ul_m       = $DEB5              ; the slot
ul_px      = $DEB6              ; the picture's left / top pixel
ul_py      = $DEB7
ul_r       = $DEB8              ; the mask row
ul_sh      = $DEB9              ; (px - 1) & 7
ul_bx      = $DEBA              ; (px - 1) >> 3
ul_cy      = $DEBB
ul_ty      = $DEBC
ul_k       = $DEBD
ul_cx      = $DEBE
ul_src     = $DEC4              ; (2)
ul_ccy     = $DEC6              ; the cell row cached in UL_CH ($FF: none)
UL_CH      = $DEC8              ; per k: 1 (HL lo, hi), $FF (no tile), 0 (not looked up yet)
UL_CELL    = $DF00              ; 60 x: the cell's offset (lo, hi), its tile, the outline's tile
UL_NC      = 60
UL_USED    = $DA00              ; WRAM 2 (with the canvas): per pool slot, in the canvas
UL_M4      = $DD90              ; WRAM 7: a picture's outline rows shifted to its cells (26 x 4)
UL_FIX     = $DD00              ; the fixed tiles a cell can show: frames $38-$3F, the fill (u_cut's U_RM)
ul_top     = $DEC7              ; the first slot above those the canvas uses
ul_fr      = $DEBF              ; the next slot to try (from ul_top up: slots taken stay taken)

ul_run:     ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ; the old outline's cells back (those the canvas still shows)
            ld a, [ul_n]
            cp UL_NC + 1
            jr c, .rn
            xor a
.rn:        ld b, a
            ld hl, UL_CELL
.rb:        ld a, b
            and a
            jr z, .rd
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a                         ; C = the tile it had
            ld a, [hl+]                     ; A = ours
            push hl
            ld hl, MC_MAP
            add hl, de
            ld e, a
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl]
            cp e
            jr nz, .rs
            ld [hl], c
            ld a, c                         ; (a fixed tile - the fill, a frame - lives in VRAM bank 1:
            cp U_T0                         ;   its attribute's bank bit back too; the send had set
            jr nc, .rs                      ;   the outline cell's to the pool's bank 0, and the fill
            set 2, h                        ;   came back as bank 0's tile $44 - a stray mark when a
            set 3, [hl]                     ;   picture moved: Order's row change)
.rs:        ld a, 7
            ldh [rSVBK], a
            pop hl
            dec b
            jr .rb
.rd:        xor a
            ld [ul_n], a
            call ul_any                     ; (no picture shown: nothing to outline - most screens;
            jr z, .x                        ;   the work below took a frame on every send)
            call ul_used
            call ul_fix
            xor a
.m:         ld [ul_m], a
            call ul_pic
            ld a, [ul_m]
            inc a
            cp 5                            ; (4: the guest's picture on the main menu, mm.s mn_guest)
            jr nz, .m
            call ul_sums
.x:         pop af
            ldh [rSVBK], a
            ret
; NZ: a member's picture is shown (OAM entry 6 m: y 1-159, tile U_PIC + 6 m)
ul_any:     ld hl, oam_buf
            ld c, U_PIC
            ld b, 5                         ; (4: the guest's)
.m:         ld a, [hl]
            and a
            jr z, .n
            cp 160
            jr nc, .n
            inc l
            inc l
            ld a, [hl-]
            dec l
            cp c
            jr z, .y
.n:         ld a, l
            add a, 24
            ld l, a
            ld a, c
            add a, 6
            ld c, a
            dec b
            jr nz, .m
            xor a
            ret
.y:         or 1
            ret

; the outline tiles marked to be sent (every send: what a slot shows can change under us, and a few
; tiles cost nothing; the sums kept here before decided nothing and cost a frame on the main menu)
ul_sums:    ld a, 7
            ldh [rSVBK], a
            ld a, [ul_n]
            and a
            ret z
            ld b, a
            ld hl, UL_CELL + 3
.e:         ld a, [hl+]                     ; ours: slot = ours - U_T0
            sub U_T0
            ld [ul_k], a
            push bc
            push hl
            call ul_dirty
            pop hl
            pop bc
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .e
            ret
; UL_USED (WRAM 2, the canvas's bank: no switching per cell): the pool slots the canvas shows
; (rows 0-17, cells 0-19); ul_top = the highest + 1
ul_used:    ld a, 2
            ldh [rSVBK], a
            xor a
            ld hl, UL_USED
            ld b, 0
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld hl, MC_MAP
            ld de, UL_USED
            ld c, 18
            ld b, 0                         ; (B: the highest + 1)
.r:         push bc
            ld c, 20
.c:         ld a, [hl+]
            sub U_T0
            jr c, .n
            ld e, a
            ld a, 1
            ld [de], a
            ld a, e
            inc a
            cp b
            jr c, .n
            ld b, a
.n:         dec c
            jr nz, .c
            ld a, b
            pop bc
            ld b, a
            ld a, l
            add a, 12
            ld l, a
            jr nc, .k
            inc h
.k:         dec c
            jr nz, .r
            ld a, 7
            ldh [rSVBK], a
            ld a, b
            ld [ul_top], a
            ld [ul_fr], a
            ret

; UL_FIX: the frames ($38-$3F) and the fill, as u_tiles puts them in VRAM
ul_fix:     ld hl, $6400 + 16 * ($F7 - $70)
            ld de, UL_FIX
            ld bc, 128
            ld a, MENU_BANK
            call rd_copy
            ld hl, $6400 + 16 * ($FF - $70)
            ld de, UL_FIX + 128
            ld bc, 16
            ld a, MENU_BANK
            jp rd_copy

; picture slot ul_m (if shown): its sprite rows, then its outline into the cells
ul_pic:     ld a, [ul_m]                    ; OAM entry 6 m: y, x, tile U_PIC + 6 m
            ld e, a
            add a, a
            add a, e
            add a, a                        ; 6 m
            ld e, a
            add a, a
            add a, a                        ; 24 m
            ld l, a
            ld h, high(oam_buf)
            ld a, [hl+]
            and a
            ret z
            cp 160
            ret nc
            sub 16
            ld [ul_py], a
            ld a, [hl+]
            sub 8
            ret c
            ret z                           ; (x 0: the outline would start off the screen)
            ld [ul_px], a
            ld a, [hl]
            sub U_PIC
            cp e
            ret nz                          ; (not a picture there)
            cp 24                           ; (slot 4: the guest's - VRAM bank 0, OBJ palette 4 - only
            jr c, .pk                       ;   with a guest: mm.s mn_guest)
            inc l
            ld a, [hl]
            cp 4
            ret nz
            ld a, [GUEST]
            and a
            ret z
.pk:
            ld a, [ul_py]
            and 7
            ret nz                          ; (pictures sit on rows)
            ld a, [ul_px]                   ; the cells: from (px - 1) / 8, shifted (px - 1) & 7
            dec a
            ld b, a
            and 7
            ld [ul_sh], a
            ld a, b
            srl a
            srl a
            srl a
            ld [ul_bx], a
            ld a, [ul_m]                    ; its job's outline rows (build.py ul_masks: UL_MSK +
            cp 4                            ;   78 job; made per send here before, a frame of the
            jr c, .jb                       ;   main menu's opening; slot 4, the guest: 24 + (guest -
            ld a, [GUEST]                   ;   1) & 7, FF3 3F/E034's pictures)
            dec a
            and 7
            add a, 24
            jr .jg
.jb:        add a, low(UL_JOB)
            ld l, a
            ld h, high(UL_JOB)
            ld a, [hl]
.jg:        ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl                      ; 78 = 64 + 8 + 4 + 2
            ld b, h
            ld c, l                         ; BC = 2 j
            add hl, hl
            push hl                         ; 4 j
            add hl, hl
            push hl                         ; 8 j
            add hl, hl
            add hl, hl
            add hl, hl                      ; 64 j
            pop de
            add hl, de
            pop de
            add hl, de
            add hl, bc
            ld de, UL_MSK
            add hl, de
            ld de, UL_M4                    ; -> UL_M4: each row shifted right by ul_sh into 4 bytes
            ld a, 26
.mr:        push af
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            push hl
            ld h, a                         ; B C H L >> ul_sh
            ld l, 0
            ld a, [ul_sh]
            cp 4                            ; (4-7: as (0 B C H) << 8 - ul_sh - fewer shifts; the
            jr nc, .lf                      ;   main menu's pictures sit at 7)
            and a
            jr z, .st
.sh:        srl b
            rr c
            rr h
            rr l
            dec a
            jr nz, .sh
.st:        ld a, b
            ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            ld a, h
            ld [de], a
            inc e
            ld a, l
            ld [de], a
            inc e
.nx:        pop hl
            pop af
            dec a
            jr nz, .mr
            jr .cr
.lf:        cpl                             ; (A = 8 - ul_sh)
            add a, 9
.ls:        sla h
            rl c
            rl b
            rl l
            dec a
            jr nz, .ls
            ld a, l
            ld [de], a
            inc e
            ld a, b
            ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            ld a, h
            ld [de], a
            inc e
            jr .nx
.cr:        ld a, [ul_py]                   ; the cell rows: (py - 1) / 8 .. (py + 24) / 8 (py on a
            srl a                           ;   row: the outline's top line is the row above's last)
            srl a
            srl a
            dec a
            ld [ul_cy], a
.cy:        ld a, [ul_cy]
            cp 18
            jr nc, .cyn                     ; (above the screen: $FF; below: none)
            xor a
.k:         ld [ul_k], a
            ld a, [ul_bx]
            ld b, a
            ld a, [ul_k]
            add a, b
            cp 20
            jr nc, .kn
            ld [ul_cx], a
            call ul_rows                    ; any outline in this cell? (DE: the mask rows, B: their
            jr z, .kn                       ;   count, C: the start - kept for ul_apply)
            push de
            push bc
            call ul_cell                    ; HL = the cell's own tile (carry: none)
            pop bc
            pop de
            call nc, ul_apply
.kn:        ld a, [ul_k]
            inc a
            cp 4
            jr nz, .k
.cyn:       ld a, [ul_py]                   ; up to the row of line py + 24
            add a, 24
            srl a
            srl a
            srl a
            ld b, a
            ld a, [ul_cy]
            cp b
            ret z
            inc a
            ld [ul_cy], a
            jr .cy

; the mask rows for cell (ul_cx = bx + ul_k, ul_cy): mask row r = 8 cy + ty - (py - 1), 0-25:
; C = the first tile row with a mask row, B = how many, DE = UL_M4 + 4 r + k; NZ if any is set
ul_rows:    ld a, [ul_py]
            dec a
            ld b, a                         ; B = py - 1
            ld a, [ul_cy]
            add a, a
            add a, a
            add a, a                        ; 8 cy
            sub b                           ; r of tile row 0 (may be < 0)
            ld c, 0
            bit 7, a
            jr z, .p
            cpl                             ; (r < 0: start at tile row -r)
            inc a
            ld c, a
            xor a
.p:         ld e, a                         ; E = the first r
            ld a, 8
            sub c
            ld b, a                         ; rows in the cell from there
            ld a, 26
            sub e
            jr c, .none
            jr z, .none
            cp b
            jr nc, .c
            ld b, a                         ; (to row 25 only)
.c:         ld a, e
            add a, a
            add a, a
            ld e, a
            ld a, [ul_k]
            add a, e
            add a, low(UL_M4)
            ld e, a
            ld d, high(UL_M4)
            push de
            push bc
            xor a
.o:         ld l, a
            ld a, [de]
            or l
            ld l, a
            ld a, e
            add a, 4
            ld e, a
            ld a, l
            dec b
            jr nz, .o
            pop bc
            pop de
            and a
            ret
.none:      xor a
            ret
; the mask rows DE (4 apart), B of them, onto tile HL from row C: on the fill only (colour 2: lo 0,
; hi 1) the outline's colour 0
ul_apply:   ld a, c
            add a, a
            add a, l
            ld l, a
            ld a, h
            adc a, 0
            ld h, a
.r:         ld a, [de]
            ld c, a
            ld a, [hl+]                     ; lo
            cpl
            and c
            ld c, a
            ld a, [hl]                      ; hi
            and c                           ; mask & ~lo & hi
            cpl
            and [hl]
            ld [hl+], a
            ld a, e
            add a, 4
            ld e, a
            dec b
            jr nz, .r
            ret

; the cell (ul_cx, ul_cy)'s own tile: HL = its pool tile in U_BUF (made the first time: a copy of
; what the cell showed, the cell given it); carry if the cell can't take one
ul_cell:    ld a, [ul_cy]                   ; DE = the offset 32 cy + cx
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [ul_cx]
            add a, l
            ld e, a
            ld a, h
            adc a, 0
            ld d, a
            ld hl, MC_MAP                   ; one of ours already? (the canvas shows a slot at or
            add hl, de                      ;   above ul_top: only this run's outline tiles are
            ld a, 2                         ;   there - the old ones were put back first; a search
            ldh [rSVBK], a                  ;   of UL_CELL per cell before)
            ld c, [hl]
            ld a, 7
            ldh [rSVBK], a
            ld a, c
            sub U_T0
            jr c, .new
            ld hl, ul_top
            cp [hl]
            jr c, .new
            ld a, c
            jr ul_tile
.new:       ld a, [ul_n]
            cp UL_NC
            ccf
            ret c
            add a, a                        ; HL = UL_CELL + 4 ul_n: the next entry
            add a, a
            add a, low(UL_CELL)
            ld l, a
            ld h, high(UL_CELL)
            push hl                         ; (HL: the next entry)
            ld hl, MC_MAP                   ; the tile shown there
            add hl, de
            ld a, 2
            ldh [rSVBK], a
            ld c, [hl]
            ld a, 7
            ldh [rSVBK], a
            ld a, c                         ; its pixels: a pool tile, a frame, the fill
            sub U_T0
            jr c, .fx
            call ul_buf
            jr .src
.fx:        ld a, c                         ; (the window frames never: the outline stops at the
            cp U_FILL                       ;   window's own edge - owner: the skin's edges changed)
            ld hl, UL_FIX + 128
            jr nz, .no
.src:       ld a, l
            ld [ul_src], a
            ld a, h
            ld [ul_src + 1], a
            ld a, [ul_fr]                   ; a free slot just above the canvas's (the view's dirty
            ld l, a                         ;   range grows by these only: u_cut keeps its free
            ld h, high(UL_USED)             ;   slots above them; UL_USED in WRAM 2)
            ld a, 2
            ldh [rSVBK], a
.s:         ld a, l
            cp U_NPOOL
            jr nc, .no
            ld a, [hl]
            and a
            jr z, .got
            inc l
            jr .s
.no:        ld a, 7
            ldh [rSVBK], a
            pop hl
            scf
            ret
.got:       ld [hl], 1
            ld a, 7
            ldh [rSVBK], a
            ld a, l                         ; (the next search from the slot after: from ul_top
            inc a                           ;   each time it walked every slot taken - 60 cells)
            ld [ul_fr], a
            ld b, l                         ; B = the slot
            pop hl
            ld [hl], e                      ; the entry: offset, the tile it had, ours
            inc hl
            ld [hl], d
            inc hl
            ld [hl], c
            inc hl
            ld a, b
            add a, U_T0
            ld [hl], a
            ld hl, ul_n
            inc [hl]
            push af
            ld hl, MC_MAP                   ; the cell shows ours
            add hl, de
            ld c, a
            ld a, 2
            ldh [rSVBK], a
            ld [hl], c
            ld a, 7
            ldh [rSVBK], a
            ld a, b                         ; the copy
            call ul_buf
            ld d, h
            ld e, l
            ld a, [ul_src]
            ld l, a
            ld a, [ul_src + 1]
            ld h, a
            ld c, 16
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .cp
            pop af
; HL = U_BUF + 16 (A - U_T0), carry clear
ul_tile:    sub U_T0
ul_buf:     swap a                          ; HL = U_BUF + 16 A
            ld l, a
            and $0F
            add a, high(U_BUF)
            ld h, a
            ld a, l
            and $F0
            ld l, a
            and a
            ret
; pool tile A changed: its bit in UF_DBM (WRAM 2; as ui.s dbm_set, this bank's copy); all registers kept
ul_dbm:     push af
            push hl
            push bc
            ld c, a
            ldh a, [rSVBK]
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            rrca
            rrca
            rrca
            and $1F
            add a, low(UF_DBM)
            ld l, a
            ld h, high(UF_DBM)
            push hl                         ; A = the tile's bit (ul_bits)
            ld a, c
            and 7
            add a, low(ul_bits)
            ld l, a
            ld a, high(ul_bits)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            ld c, a                         ; (both banks' bitmaps: uflush.s UF_DB1, UF_DB0)
            push hl                         ; (hufl bit 0: the V-Blank's fill has work, main.s uf_vbl)
            ld hl, hufl
            set 0, [hl]
            pop hl
            ld a, c
            or [hl]
            ld [hl], a
            ld a, l
            add a, $20
            ld l, a
            ld a, c
            or [hl]
            ld [hl], a
            ld a, b
            ldh [rSVBK], a
            pop bc
            pop hl
            pop af
            ret
ul_bits:     db 1, 2, 4, 8, 16, 32, 64, 128
; pool slot A dirty: u_dlo / u_dhi take it in (and its bit: dbm_set)
ul_dirty:   call ul_dbm
            ld c, a
            ld a, [u_dlo]
            ld e, a
            ld a, [u_dhi]
            cp e
            jr nz, .x
            ld a, c
            ld [u_dlo], a
            inc a
            ld [u_dhi], a
            ret
.x:         ld a, c
            cp e
            jr nc, .h
            ld [u_dlo], a
.h:         ld a, c
            inc a
            ld e, a
            ld a, [u_dhi]
            cp e
            ret nc
            ld a, e
            ld [u_dhi], a
            ret
