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
UL_TIL     = $DE00              ; a picture's 6 tiles (96)
UL_SPR     = $DE60              ; its opaque pixels: 26 rows x 3 bytes (rows -1 .. 24, x -1 .. 22)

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
ul_mb      = $DEC0              ; a mask row shifted to the cells (4)
ul_src     = $DEC4              ; (2)
ul_ccy     = $DEC6              ; the cell row cached in UL_CH ($FF: none)
UL_CH      = $DEC8              ; per k: 1 (HL lo, hi), $FF (no tile), 0 (not looked up yet)
UL_CELL    = $DF00              ; 60 x: the cell's offset (lo, hi), its tile, the outline's tile
UL_NC      = 60
UL_USED    = $DA00              ; WRAM 2 (with the canvas): per pool slot, in the canvas
UL_M4      = $DD90              ; WRAM 7: a picture's outline rows shifted to its cells (26 x 4)
UL_FIX     = $DD00              ; the fixed tiles a cell can show: frames $38-$3F, the fill (u_cut's U_RM)
UL_CK      = $D800              ; WRAM 5 (the battle's 8 x 16 mode's bank, idle in menus): per pool slot
                                ;   valid (1), the outline tile's sums as last sent (UL_CK - 1 = 0: none
                                ;   valid: ui.s u_cls)
ul_top     = $DEC7              ; the first slot above those the canvas uses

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
            cp 4
            jr nz, .m
            call ul_sums
.x:         pop af
            ldh [rSVBK], a
            ret
; NZ: a member's picture is shown (OAM entry 6 m: y 1-159, tile U_PIC + 6 m)
ul_any:     ld hl, oam_buf
            ld c, U_PIC
            ld b, 4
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

; the outline tiles sent only when changed (UL_CK): a tile not rewritten keeps u_cut's free slots
; (those outside the dirty range) for the view's own tiles. The slots the coming upload rewrites
; (u_dlo .. u_dhi) lose their sums first: what they show then is not an outline we sent.
ul_sums:    ld a, 5
            ldh [rSVBK], a
            ld a, [UL_CK - 1]               ; (0 after a new screen: all sums dropped)
            and a
            jr nz, .v
            ld hl, UL_CK
            ld bc, 3 * U_NPOOL
.v0:        xor a
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .v0
            ld a, 1
            ld [UL_CK - 1], a
.v:         ld a, [u_dlo]                   ; the dirty range's sums dropped
            ld e, a
.dr:        ld a, [u_dhi]
            cp e
            jr z, .dd
            jr c, .dd
            ld a, e
            call ul_ckp
            ld [hl], 0
            inc e
            jr .dr
.dd:        ld a, 7
            ldh [rSVBK], a
            ld a, [ul_n]
            and a
            ret z
            ld b, a
            ld hl, UL_CELL + 3
.e:         push bc
            push hl
            ld a, [hl]                      ; ours: slot = ours - U_T0
            sub U_T0
            ld [ul_k], a
            call ul_buf                     ; D = sum, E = rotated xor of its 16 bytes
            ld c, 16
            ld de, 0
.s:         ld a, [hl+]
            ld b, a
            add a, d
            ld d, a
            ld a, b
            xor e
            rlca
            ld e, a
            dec c
            jr nz, .s
            ld a, 5
            ldh [rSVBK], a
            ld a, [ul_k]
            call ul_ckp                     ; HL = UL_CK + 3 slot
            ld a, [hl+]
            and a
            jr z, .ch
            ld a, [hl+]
            cp d
            jr nz, .ch2
            ld a, [hl]                      ; (sent again every flush, 2026-11-29: what a slot shows
            cp e                            ;   can change under us - uflush.s's moves, other
.ch2:       dec hl                          ;   screens' words - and a few tiles cost nothing)
.ch:        dec hl
            ld [hl], 1
            inc hl
            ld [hl], d
            inc hl
            ld [hl], e
            ld a, 7
            ldh [rSVBK], a
            ld a, [ul_k]
            call ul_dirty
            jr .nx
.same:      ld a, 7
            ldh [rSVBK], a
.nx:        pop hl
            pop bc
            ld de, 4
            add hl, de
            dec b
            jr nz, .e
            ret
; HL = UL_CK + 3 A (A = slot; BC used, DE kept)
ul_ckp:     ld l, a
            ld h, 0
            ld c, l
            ld b, h
            add hl, hl
            add hl, bc
            ld bc, UL_CK
            add hl, bc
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
            jr z, .x0                       ; (x 0: the outline would start off the screen)
            ld [ul_px], a
            ld a, [hl]
            sub U_PIC
            cp e
            ret nz                          ; (not a picture there)
            ld a, [ul_py]
            and 7
            ret nz                          ; (pictures sit on rows)
            ld a, [ul_m]                    ; its tiles: CHGFX_BANK $4000 + $2A0 job
            add a, low(UL_JOB)
            ld l, a
            ld h, high(UL_JOB)
            ld a, [hl]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld b, 20
.j:         add hl, de
            dec b
            jr nz, .j
            ld de, $4000
            add hl, de
            ld de, UL_TIL
            ld bc, 96
            ld a, CHGFX_BANK
            call rd_copy
            jr .go
.x0:        ret
.go:        ld hl, UL_SPR                   ; the opaque rows: row 0 and 25 empty
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld c, 0                         ; sprite row
.sr:        ld a, c                         ; tiles: (row / 8) x 2 (left), + 1 (right)
            and $F8
            add a, a
            add a, a                        ; (row / 8) x 32 = 2 tiles x 16
            ld e, a
            ld a, c
            and 7
            add a, a
            add a, e
            ld e, a
            ld d, high(UL_TIL)
            ld a, e
            add a, low(UL_TIL)
            ld e, a
            ld a, [de]                      ; left: lo | hi
            inc de
            ld b, a
            ld a, [de]
            or b
            ld b, a                         ; B = L
            ld a, e
            add a, 15
            ld e, a
            ld a, [de]
            inc de
            push bc
            ld b, a
            ld a, [de]
            or b                            ; A = R
            pop bc
            ld d, a                         ; D = R, B = L: positions 1-16 of 24
            srl b                           ; byte 0 = L >> 1
            ld a, d
            rra                             ; (carry: L's bit 0) byte 1 = L << 7 | R >> 1
            ld e, a
            ld a, 0
            rra                             ; byte 2 = R << 7
            ld [hl], b
            inc hl
            ld [hl], e
            inc hl
            ld [hl+], a
            inc c
            ld a, c
            cp 24
            jr nz, .sr
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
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
            xor a                           ; the outline rows, shifted to the cells: UL_M4
.mr:        ld [ul_r], a
            call ul_mrow
            ld a, [ul_r]
            add a, a
            add a, a
            add a, low(UL_M4)
            ld e, a
            ld d, high(UL_M4)
            ld hl, ul_mb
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
            ld a, [ul_r]
            inc a
            cp 26
            jr nz, .mr
            ld a, [ul_py]                   ; the cell rows: (py - 1) / 8 .. (py + 24) / 8 (py on a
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
            call ul_rows                    ; any outline in this cell? (HL: its first row)
            jr z, .kn
            call ul_cell                    ; HL = the cell's own tile (carry: none)
            jr c, .kn
            push hl
            call ul_rows                    ; (DE: the mask rows, B: their count, C: the start)
            pop hl
            call ul_apply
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

; ul_mb = (S[r-1] | S[r+1] | S[r] << 1 | S[r] >> 1) & ~S[r], shifted right by ul_sh into 4 bytes
ul_mrow:    ld a, [ul_r]
            ld b, a
            add a, a
            add a, b                        ; 3 r
            add a, low(UL_SPR)
            ld l, a
            ld h, high(UL_SPR)              ; HL = S[r]
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            ld d, a                         ; B C D = S[r]
            dec hl
            dec hl
            ld e, 0                         ; E: row r's own bytes kept below
            push hl
            ; S >> 1 | S << 1
            ld a, b                         ; (left byte)
            srl a
            ld [ul_mb], a
            ld a, c
            rra
            ld [ul_mb + 1], a
            ld a, d
            rra
            ld [ul_mb + 2], a
            sla d                           ; S << 1 (B C D shifted, then restored from HL)
            rl c
            rl b
            ld a, [ul_mb]
            or b
            ld [ul_mb], a
            ld a, [ul_mb + 1]
            or c
            ld [ul_mb + 1], a
            ld a, [ul_mb + 2]
            or d
            ld [ul_mb + 2], a
            pop hl
            push hl
            ld a, l                         ; | S[r - 1] (row 0: none)
            sub 3
            ld l, a
            ld a, [ul_r]
            and a
            jr z, .np
            ld a, [hl+]
            ld b, a
            ld a, [ul_mb]
            or b
            ld [ul_mb], a
            ld a, [hl+]
            ld b, a
            ld a, [ul_mb + 1]
            or b
            ld [ul_mb + 1], a
            ld a, [hl]
            ld b, a
            ld a, [ul_mb + 2]
            or b
            ld [ul_mb + 2], a
.np:        pop hl
            push hl
            ld a, [ul_r]                    ; | S[r + 1] (row 25: none)
            cp 25
            jr z, .nn
            ld a, l
            add a, 3
            ld l, a
            ld a, [hl+]
            ld b, a
            ld a, [ul_mb]
            or b
            ld [ul_mb], a
            ld a, [hl+]
            ld b, a
            ld a, [ul_mb + 1]
            or b
            ld [ul_mb + 1], a
            ld a, [hl]
            ld b, a
            ld a, [ul_mb + 2]
            or b
            ld [ul_mb + 2], a
.nn:        pop hl                          ; & ~S[r]
            ld a, [hl+]
            cpl
            ld b, a
            ld a, [ul_mb]
            and b
            ld b, a
            ld a, [hl+]
            cpl
            ld c, a
            ld a, [ul_mb + 1]
            and c
            ld c, a
            ld a, [hl]
            cpl
            ld d, a
            ld a, [ul_mb + 2]
            and d
            ld d, a
            ld e, 0                         ; B C D E >> ul_sh
            ld a, [ul_sh]
            and a
            jr z, .st
.sh:        srl b
            rr c
            rr d
            rr e
            dec a
            jr nz, .sh
.st:        ld hl, ul_mb
            ld [hl], b
            inc hl
            ld [hl], c
            inc hl
            ld [hl], d
            inc hl
            ld [hl], e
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
            ld a, [ul_n]                    ; one of ours already?
            ld b, a
            ld hl, UL_CELL
.f:         ld a, b
            and a
            jr z, .new
            ld a, [hl+]
            cp e
            jr nz, .f3
            ld a, [hl]
            cp d
            jr nz, .f3
            inc hl
            inc hl
            ld a, [hl]                      ; ours
            jr ul_tile
.f3:        inc hl
            inc hl
            inc hl
            dec b
            jr .f
.new:       ld a, [ul_n]
            cp UL_NC
            ccf
            ret c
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
            ld a, [ul_top]                  ; a free slot just above the canvas's (the view's dirty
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
