; FF2 native engine: Extras' RAM. Our own code; FF1's Extras (owner, 2026-12-05: as FF1's on its latest
; branch), opened only from the title screen (one further down than its last choice: docs/gb-title-screen.md
; "Extras"): the Sound Test (28 of FF2's songs, by our names, from the user's ROM through the native driver),
; the Bestiary; once earned the Certificate (every monster met: the gold frame, the Gold windows, the Game
; Boy Printer), the Arena (a file in use and a monster met) and the Boss Rush (the Emperor met). The codes
; (the Sound Test code) live in Config's Game page. The code is in the Bestiary's bank (src/best.s).


section wram, $D6E0
ex_song:    ds 1            ; the song under the hand (kept)
ex_k:       ds 1            ; the item under the hand (kept)

section wram, $C2F0
ex_hist:    ds 8            ; the last eight songs played (the code)
ex_n:       ds 1            ; items shown
ex_ids:     ds 5            ; their ids (0 Sound Test, 1 Bestiary, 2 Certificate, 3 Arena, 4 Boss Rush)
ex_r:       ds 1            ; a page's row under the hand
ex_msg:     ds 1            ; the Sound Test: the code just found / the Boss Rush's outcome

section wram, $D7F5
ex_t:       ds 3            ; the Boss Rush's time (frames)
ex_f:       ds 2            ; frames at a battle's start
ex_i:       ds 1            ; the Boss Rush's battle

