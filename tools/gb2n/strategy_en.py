"""The FF2 Bestiary's Strategy pages (owner, 2026-12-02): a fight strategy for each monster as the NES game
plays it. They began as translations of the 攻略法 notes of "ファイナルファンタジー2 完全攻略" (cour89.com/ff2/,
for the PSP / iOS / Android release; credited in docs/credits.md, not in the game), then were set to the data in
the user's ROM: every weakness, resistance, ailment, action, drop and HP figure named here is checked against
the ROM at build time (strategy.py check), and nothing only another release has is kept.

{Name}: an item or spell of the user's ROM, drawn with its in-game icon; the build refuses one it cannot find.
Paragraphs: blank line ('\\n\\n').

Claims (strategy.py check), separated by ';':
  weak:E / resist:E / absorb:E   element E (ice body poison death bolt mind fire matter) among the monster's weak /
                                 resisted / absorbed elements;  noweak  no weakness
  type:T                         T (undead were dragon mage giant heavy aquatic aerial) among its types;  undead
  st:S / nost                    its hits inflict S (death stone toad amnesia curse venom blind confusion
                                 paralysis mini silence sleep poison) / nothing
  special:X                      its hits drainhp / drainmp / ripper / heal
  casts:X / nocast / runs        X among its actions (while it has MP) / no action but Fight / it may Run
  drop:I / nodrop                I among its drops / it drops no item (gil only)
  hp=N hp<N hp>N mp=.. hits=..   its HP, MP, hits per attack

ENTRIES: (the site's page number, FF2 monster id, text, claims)."""

ENTRIES = [
]
