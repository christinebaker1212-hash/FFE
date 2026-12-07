# Link Battle: cross-game multiplayer for FF1, FF2 and FF3 on Game Boy — design spec

Status: **draft for the owner's approval** (2026-12-07). Nothing here is built yet. Mock-ups:
`docs/link-battle/mockups/` (made by `tools/link/mockups.py`). The figures in them are
placeholders: the build will use each game's own sprites from the user's ROMs.

"Link Battle" is a working name.

## 0. Gate (owner's rule 1)

The mode is built only once every release ROM can be played from start to finish without
scripts. Invincibility and other hacks are allowed.

| Game | Branch | State (2026-12-07) |
|---|---|---|
| FF1 | `claude/compassionate-bell-bo3yq2` | Owner's playthrough and real-hardware run passed (2026-11-26) |
| FF2 | `claude/zealous-hypatia-3sn3fr` | Reached THE END only in a driven (scripted) run (2026-12-06). **Owner's playthrough pending** |
| FF3 | `claude/optimistic-archimedes-i1pifh` | Reached THE END only in a driven run (2026-12-05/06). **Owner's playthrough pending** |

Until the gate is passed, only work that adds nothing to the ROMs goes ahead: this spec, the
mock-ups and the Python reference model (section 11). Two things from the playthroughs also feed
the balance work: saves from the end of each game, and the owner's sense of how strong a
late-game party feels.

## 1. The owner's rules (binding, 2026-12-07)

| # | Rule | Where this spec meets it |
|---|---|---|
| R1 | The release ROMs are completable before the mode is made | Section 0 |
| R2 | The mode has parity on all three ROMs, even while each ROM keeps being edited in its own thread | Section 3 |
| R3 | Every game connects to every game (1-1, 1-2, 1-3, 2-2, 2-3, 3-3) | Sections 2 and 4 |
| R4 | Every hardware pairing works (DMG, Pocket, Color, Advance in any pair) | Section 4.1 |
| R5 | Bring the save file's party, or one fully custom party (own game only: owner, 2026-12-07) | Sections 5 and 8 |
| R6 | Loosely balanced to FF3's standard | Section 7 |
| R7 | Sprites of all three games in the battle | Section 9 |
| R8 | A battle system of its own, with its own animations, using all three games' graphics sparingly | Section 6 |
| R9 | Unlocked before a new game has begun | Section 10 |

Also decided by the owner on 2026-12-07: every build needs **both** NES ROMs (FF I・II and FF III).

## 2. Architecture: one shared module, three thin adapters

```
          FF1 ROM (4 MB)              FF2 ROM (4 MB)              FF3 ROM
   +----------------------+    +----------------------+    +----------------------+
   | FF1 native engine    |    | FF2 native engine    |    | FF3 native engine    |
   |  + adapter (small)   |    |  + adapter (small)   |    |  + adapter (small)   |
   +----------------------+    +----------------------+    +----------------------+
   | LINK MODULE          | == | LINK MODULE          | == | LINK MODULE          |
   | byte-identical banks |    | byte-identical banks |    | byte-identical banks |
   +----------------------+    +----------------------+    +----------------------+
```

- **The link module** is one program: link layer, party select, party editor, battle, results,
  the three games' battle data and sprites. It is built once from `tools/link/` and both
  Japanese ROMs, and the same bytes go into all three cartridges at the same bank numbers.
  It knows which cartridge it is in from the adapter, and it offers only that game in the
  editor (R5).
- **The adapter** is the only per-game code. It adds:
  - the Link Battle row on the game's own title menu (R9);
  - a reader that turns one of the game's save files into a Universal Party Record (section 5);
  - the cart RAM area for custom parties and records;
  - an entry into the module, and the game's soft-reset entry for the way back.

  The adapter sits behind a fixed table at the same bank-0 address in all three ROMs (the address
  is chosen at implementation, from each engine's free space), versioned as the adapter ABI.
- **The module owns the machine while it runs.** It is entered from the title screen, with no
  game state to keep. It uses all of work RAM (only the plain Game Boy's 8 KB, so it runs
  everywhere), all of VRAM and its own interrupt handlers. It leaves through the game's soft reset
  back to the title. Each engine already passes Lot Check's soft-reset rules.
- **Placement.** The module's banks need the same bank numbers in all three ROMs. FF2 has 64+
  unused banks out of 256; free space in FF1 and FF3 is still to be measured. If 32 common free
  banks cannot be found, all three builds move to 8 MB MBC5 and put the module in banks 256+,
  above everything that exists today. This needs a flash cart that takes 8 MB ROMs.

## 3. Parity (R2)

Parity is enforced by construction and checked by tools, not left to care.

1. **Byte-identical module.** The module image depends only on (a) the `tools/link/` sources
   at a released version and (b) the two Japanese ROMs, which are pinned by SHA-1 in
   `README.md`. It does not read the game branches' code, their English builds or their
   translation files. Names (items, spells, classes, jobs, characters) come from a name table in
   `tools/link/`, generated from `script/` when a module version is released.
2. **Version check on every connection.** The module version is a CRC-32 of the module image.
   Both cartridges exchange it in the handshake. If the values differ, the battle is refused
   with "Versions differ" (mock-up m16). Two builds that disagree can never play an
   out-of-step battle.
3. **Build check.** `tools/link/parity.py FF1.gb FF2.gb FF3.gbc` extracts the module banks from
   the three built ROMs and fails unless they are identical and match the released version.
4. **Ownership.** `tools/link/` is changed only in the Link Battle thread. Game threads take a
   released version as it is (copied, with a `LINK_VERSION` file the build checks against the
   content hash), and change only their adapter, within the ABI. This needs a line in each game
   branch's `CLAUDE.md`, which is the owner's call (section 13, Q8).
5. **What a game thread's edits do not reach.** The battle uses the original games' numbers
   (weapon power, spell effects, equip rules) from the Japanese ROMs. If a game thread rebalances
   that game, the link battle keeps the originals until the change is brought into the module on
   purpose. That is the price of R2 (section 13, Q6). Save files keep working: the adapter maps a
   save's items and spells by the game's own ids.

## 4. The link

### 4.1 Hardware (R4)

| Cartridge | DMG | Pocket / Light | Color | Advance / SP (in Color mode) | Super Game Boy | Super Game Boy 2 |
|---|---|---|---|---|---|---|
| FF1, FF2 (dual-mode) | yes | yes | yes | yes | **no link port** | yes |
| FF3 (Color only) | — | — | yes | yes | — | — |

- Every pairing in the table works. "FF3 on a plain Game Boy" does not exist: FF3 is a
  Color-only cartridge. An FF3 cartridge in a Color can link to an FF1 cartridge in a DMG.
- The module uses only the serial mode every model has: 8192 Hz clock, the leading side's
  internal clock. It never uses the Color's fast serial clock, which the DMG lacks. A Color
  running in double speed clocks at 16384 Hz. The following side takes any clock, so nothing in
  the protocol depends on the rate.
- Cables are a hardware matter, not software. A DMG uses the large plug; Pocket, Light, Color and
  Advance use the small one, so a mixed pair needs a cable or adapter that fits both. An Advance
  needs a Game Boy Color link cable (its own Advance cable does not carry Game Boy games).
- The Super Game Boy (1) has no link port. The module detects it from the boot registers (the same
  check the engines already make) and says so instead of searching.

### 4.2 Roles

There is no host / guest question for the player (mock-up m09). Both sides start as followers
with the serial interrupt armed. Each side, at a random interval of 4-12 frames, offers a
HELLO byte as leader. The first HELLO that is answered fixes the roles. If both offer at
once, both drop back and draw new intervals.

### 4.3 Packets

- Byte level: the leader sends a byte, waits about 120 µs and sends the next. The follower's
  serial interrupt reloads SB at once. A late follower costs a byte, never the session, because
  of the packet layer.
- Packet: `$A5 type seq len payload[0..64] crc16`. ACK / NAK, up to 8 resends, then
  "Link lost" (m16). Nothing waits on a timer measured in CPU time; timeouts count frames.
- Throughput: about 1 KB per second at 8192 Hz. A party record (section 5, about 300 bytes)
  takes under half a second. A round's orders (about 24 bytes) are not noticeable.

### 4.4 Session

| Step | Packet | Contents |
|---|---|---|
| 1 | HELLO | magic `FFLB`, module version (CRC-32), adapter ABI, game id (1/2/3), model (DMG / MGB / CGB / AGB / SGB2), half of the battle seed |
| 2 | RULE | the leader's rule: level cap, round limit (section 6.7); the follower shows it and accepts or leaves |
| 3 | PARTY | each side's Universal Party Record, in chunks |
| 4 | READY | both pressed A on the versus screen (m10) |
| 5 | ROUND (repeated) | the four orders of the side, plus the CRC-32 of the battle state after the last round |
| 6 | RESULT | win / loss / draw, kept in each cartridge's record |

### 4.5 Determinism

Both cartridges run the same battle code on the same inputs, so they compute the same battle.
Only orders cross the cable.

- The seed is a mix of both halves, and the RNG is the module's own 32-bit xorshift (no game's RNG
  table).
- Integer arithmetic only. Nothing in the battle reads timers, LY, frame counts or the model.
  Animations may look different per model, but the battle state never does.
- Each ROUND carries the state CRC. A mismatch is a bug: the battle ends as no contest and both
  sides keep the round number for the report.

## 5. The Universal Party Record (UPR)

This is what a save file or custom slot becomes, and what crosses the cable. It is in each
game's own terms; the conversion to battle numbers (section 7) runs on both cartridges, from the
module's tables.

| Part | Bytes | Contents |
|---|---|---|
| Header | 16 | magic `UP`, format version, game id, source (file 1-3 / custom A-C), flags |
| Member x 4 | 72 each | name (8, the module's encoding), identity (FF1 class 0-11 / FF2 character or guest / FF3 job 0-21 + which of the four), level, job level (FF3), HP / max, MP / max (FF2), the game's own stats (5 or 6), equipment by the game's item ids (FF1 4 slots + weapon; FF2 hands, head, body, arms; FF3 hands, head, body, arms), spells (FF1/FF3: a bit set per level + charges per level; FF2: up to 16 spells with their levels), FF2 weapon skills (8 levels), FF2 battle items (2), status flags |
| Pack | 16 | battle items carried by the party (FF1 potions, FF3 items: up to 8 kinds x count) |
| Check | 2 | CRC-16 |

Total about 320 bytes. The adapter's save reader fills it for files 1-3. Custom parties are
stored as UPRs in cart RAM.

## 6. The battle system (R8): draft rules

Only the arrangement and the rules below are new. Its own pieces are simultaneous orders, a
visible resolution strip, Stance and Focus, none of which FF1-3 have in this form. None of the
three games' turn structure, rows or MP or charge systems is used as is.

### 6.1 Arena and layout

Two parties of four face each other: the rival above, facing down, and you below, seen from
behind (layout A, m11-m12). The figures are the games' 16 x 16 field sprites. Those have front and
back frames for every class and job, and all eight fit the hardware: 8 objects on any line
(8 x 16 mode), under the limit of 10. Layout C (m13) adds a close-up band with the two acting
members' own battle sprites for each action. Layout B (m14) is the games' side view, for
comparison. **The owner picks one** (Q1).

### 6.2 A round

1. **Orders, both players at once.** Each player gives their four members one order each:
   Attack, Signature, Magic, Item or Guard, with a target, plus a Stance (6.4). Nobody waits
   through the other side's turns. The top line shows when the rival is done (m11). An optional
   order timer is part of the rule (Q7).
2. **Resolution.** When both sides are locked in, all eight actions run in the order of the
   strip (m12). The order is speed plus a small roll, minus the order's weight. Guard always goes
   first, quick items and attacks come early, big spells late.
3. **End of round.** Statuses tick (poison, regen) and Focus rises (6.5).

### 6.3 Orders

| Order | Effect |
|---|---|
| Attack | One strike with the equipped weapon (both hands where the game allows it). Its power includes the member's mastery (FF1 level-based hits, FF2 weapon skill, FF3 job level), shown as one blow, not a string of hits |
| Signature | The member's special: FF3 job commands (table below); FF1 and FF2 members are an open question (Q4) |
| Magic | A known spell, paid in Focus |
| Item | An item from the party pack (FF1, FF3), the member's own two slots (FF2), or equipment that casts a spell when used (FF1 and others) |
| Guard | Damage taken halved this round, +2 Focus, resolves first |

FF3's job commands as Signatures (first draft):

| Command (project names) | In the Link Battle |
|---|---|
| Jump (Dragon Knight) | Leaves the arena this round, cannot be targeted, lands first next round for x2 |
| Steal (Thief) | Takes one item from the rival's pack for this battle |
| See Through (Scholar) | Shows a rival's HP, Focus, weak points and status for the rest of the battle |
| Terrain (Geomancer) | An elemental strike chosen by the round number (the arena "shifts") |
| Charge (Karateka) | Stores power: the next Attack x2 (x3 after two Charges) |
| Throw (Ninja) | Throws a weapon or shuriken from the pack: strong, cannot miss |
| Sing / Scare / Cheer (Bard) | Party-wide buff or rival-wide debuff for 3 rounds |
| Summons (Illusionist, Summoner, Sage) | Under Magic: big area spells at a high Focus cost |
| Bolt (any) | Not offered: there is no escape in a duel. "Yield" in the order menu gives up |

### 6.4 Stance (new)

Each member's order carries a Stance: **Press** (deals x1.25, takes x1.25) or **Hold** (deals
x0.8, takes x0.8). It is chosen with SELECT while ordering and shown in the order window (m11).
It replaces rows: FF1 has none, FF2 and FF3 do.

### 6.5 Focus (new): the one magic resource

- FF1 and FF3 count charges per spell level. FF2 counts MP. In the battle, all of these become
  **Focus**, a pool per member.
- Starting Focus is the member's magic capacity on FF3's scale (section 7). For FF1/FF3 that
  is the sum of charges, weighted by spell level; for FF2 it is MP.
- A spell costs Focus by its tier, the same table for every game.
- Focus regenerates +1 each round and +2 more on Guard, so a long battle never runs dry entirely
  and spellcasters stay in it.

### 6.6 Effects that need a rule in a duel

Instant death and petrification (FF1 Death, Kill, Break; FF2 Death, Break, Toad; FF3 Death,
Break, Toad and the like) can end a duel in one round. Draft: these keep their effect, but
their success chance is capped (25%) and set against the target's Will, so they are a gamble,
not a sure win (Q3). Escape, Teleport and Warp spells are not offered.

### 6.7 The rule (agreed before each battle)

- **Level cap:** the Universal level limit (30 / 50 / 70 / 99). A member above it is scaled down
  for this battle only; nothing is saved.
- **Round limit:** 20 / 30 / 50 / none. At the limit, the side with the larger share of its
  total HP left wins; equal shares are a draw.
- The leading cartridge's rule applies, and it is shown to both before READY (m10).

### 6.8 Results

Win, loss or draw is shown with a few numbers (m15). Each cartridge keeps a record per rival
game in cart RAM. Battles change nothing in the save files: no EXP, items or gil.

## 7. Balance (R6): everything on FF3's scale

FF3's numbers are used as they are. FF1's and FF2's are first read as "how far along that
game's own scale" and then put at the same point on FF3's.

| | FF1 | FF2 | FF3 (the standard) |
|---|---|---|---|
| Level cap | 50 | none (stats grow by use) | 99 |
| HP cap | 999 | 9999 | 9999 |
| Stat cap | 99 | 99 | 99 |
| Magic | charges, 8 levels, max 9 | MP 999, spell levels 1-16 | charges, 8 levels, max 9 |
| Mastery | hits grow with level / class | weapon skills 1-16 | job level 1-99 |

**Method.** For every battle number (HP, Power, Hit, Guard, Evade, Magic, Will, Speed, Focus), each
game has a piecewise-linear map onto FF3's value. It has three anchors:

1. **Start:** a new party of that game maps to a new FF3 party.
2. **End:** a typical final-dungeon party of that game maps to a typical final-dungeon FF3 party.
   These come from end-game saves (the owner's playthroughs, plus the driven runs), so the
   middle of the curve matches how the games actually play, not only their caps.
3. **Cap:** that game's maximum maps to FF3's maximum. An FF1 level-50 Knight with 999 HP and a
   full set of best gear stands where an FF3 level-99 party member does.

Universal level: FF1 is piecewise from 1->1 to 50->99, through the end-game anchor. FF2 is derived
from max HP and the best weapon skill.

The anchors are numbers of ours in `tools/link/`, not game bytes. They are tuned in the Python
reference model: thousands of simulated battles between typical parties of each game at each
stage, aiming at roughly even odds at equal Universal level. "Loosely balanced" is the target:
the result is a report the owner reviews, not a proof.

Equipment and spells keep their own game's names and relative strength. A spell's battle power
comes from a table of ours: (game, spell) -> effect family, element, tier and target, filled
for every spell of the three games.

## 8. Choosing and building a party (R5)

- **Choose** (m02): files 1-3 of this cartridge's game and custom A-C. On a blank cartridge,
  only the custom slots can be picked.
- **Custom parties: own game only** (owner, 2026-12-07). Everything is set by hand, within the
  game's own rules, read from the ROM: who may equip what, which spells a class or job can learn,
  the stat caps.

| Game | Pages |
|---|---|
| FF1 | Basic (class: all 12, the promoted included; name; level 1-50; max HP; Str / Agi / Int / Vit / Luck) · Equipment (weapon + 4 armour, only what the class may equip; equipment with a use-spell shows it, m05) · Magic (8 levels, 3 of 4 spells per level as in FF1, charges 1-9 per level, m06) · Items (potions) |
| FF2 | Basic (name; max HP / MP; the six stats) · Equipment · Weapon skills (8 x 1-16, m07) · Magic (up to 16 spells, each level 1-16) · Battle items (2 slots each). The fourth member is chosen from Minwu, Josef, Gordon, Leila, Richard and Leon (m03) |
| FF3 | Job (all 22 from the start; job level 1-99; level 1-99; stats, m08) · Equipment (hands, head, body, arms; job rules) · Magic (spells the job can cast, charges per level) · Items (the party pack) |

- START on a basic page fills the typical values for the chosen level from the game's own growth
  tables (FF1 class tables, FF3 job tables). Everything stays editable after.
- A green line on each page shows the battle value (section 7), so the player sees what the
  numbers become.
- A save file's party can be copied into a custom slot and edited there.

## 9. Graphics and space (R7, R8)

- **Sprites from all three games** come from the user's ROMs at build time. For each class,
  job, character and guest the module stores: field sprites (front and back, 2 frames each,
  16 x 16) for the arena, the 8 x 8 heads for the order strip, and the battle sprite poses
  (16 x 24) for layout C. The plain Game Boy gets pre-shaded copies made by the build (the
  method the FF1/FF2 ports already use), so FF3's figures show on a DMG facing an FF1 cartridge.
- **Animations of its own, from shared tiles.** One small set of effect tiles is drawn from all
  three games' spell and weapon effects: flame, ice, bolt, light, dark, slash, impact, sparkle.
  It is recoloured per element and animated by our own motion scripts (paths, scaling by tile
  choice, raster wobble where the FF1 port's `fx.s` already does it). Every spell family uses
  these few tiles instead of carrying each game's full animation set.
- **Windows and font:** the mock-ups show one universal look, with the project's own font. The
  other choice is each player seeing their own game's window frame and font, which the module can
  hold all three of (Q2).
- **Budget (estimates, to be measured):**
  - ROM: code 60-100 KB, sprites ~250 KB with DMG copies, effects ~30 KB, tables and names
    ~70 KB; under 512 KB, which is 32 banks.
  - Work RAM: under 8 KB (battle state ~1 KB, two UPRs, buffers).
  - VRAM (DMG, 384 tiles): font ~96, windows ~12, stage ~24, 8 figures x 2 frames ~64, heads 8,
    effects ~48, close-up ~24.
  - Cart RAM: ~1.5 KB (3 custom parties, records).
  - Sprites per line: 8 of 10 in the arena. The mock-up script checks this on every screen.

## 10. Before a new game (R9), title and cart RAM

- Each game's title menu gets one row, Link Battle (m01). It is there on a blank cartridge,
  because the module needs no save: with no save it offers only custom parties.
- Cart RAM: one fixed area per game for the link data, inside its existing cart RAM (each
  engine's size and free space are still to be confirmed). It is enabled only around
  each access, with a checksum and an explicit message on a bad block (Lot Check 2.3, as the
  engines already do).

## 11. How it will be checked

1. **Python reference model** (`tools/link/ref/`): the battle rules, the balance maps and the
   UPR conversion. It is the oracle for the SM83 battle code, which must produce the same state
   for the same seed and orders, compared round by round, as the ports' firstdiff checks did. It
   also runs the balance simulations (section 7).
2. **Two linked emulators**: two SameBoy cores in one process with their serial ports joined
   (SameBoy's link API), driven by our `sbsh` scripts. The matrix covers 6 game pairs x every
   model pair (FF1/FF2: DMG, Pocket, Color, Advance, SGB2; FF3: Color, Advance), with random
   orders over full battles, the state CRC checked each round, and fault injection (dropped and
   corrupted bytes, cable pulled).
3. **Parity**: `tools/link/parity.py` on every build of every game.
4. **Lot Check**: the strict SameBoy checker at 0 on every model, soft reset in every module
   state, no lag frames.
5. **Real hardware**: the owner, with the pairs they have.

## 12. Milestones

| # | Work | Needs |
|---|---|---|
| L0 | This spec and the mock-ups approved | Owner |
| L1 | Gate: owner's playthroughs of FF2 and FF3 | Owner |
| L2 | Python reference model, effect and balance tables, balance report | L0 |
| L3 | Module build: data from both Japanese ROMs, the module banks, `parity.py` | L0 |
| L4 | Link layer and handshake on the two-emulator rig, every model pair | L1, L3 |
| L5 | Party select and the editor, per game | L4 |
| L6 | Battle in SM83 matched to the reference; presentation, animations | L2, L5 |
| L7 | Adapters in the three games (title row, save reader, cart RAM), integration | Q8 |
| L8 | Full matrix, Lot Check, owner's hardware tests | L7 |

## 13. Questions for the owner

| # | Question | Recommendation |
|---|---|---|
| Q1 | Battle layout A (arena, field figures), B (side view) or C (A + close-up band)? | C: own identity, every game's battle sprites still seen, fits the DMG |
| Q2 | One universal window look, or each player's own game's frame and font? | Universal: the mode reads as its own system |
| Q3 | Instant death and petrification in a duel: capped chance (draft), off, or as in the games? | Capped |
| Q4 | Give FF1 and FF2 members a Signature (from FF1 class / FF2 best weapon skill), so FF3's job commands aren't a free edge? | Yes; drafts for approval before L6 |
| Q5 | Default rule: level cap 99, 30 rounds? | Yes |
| Q6 | Link battles use the original games' data, so a game thread's rebalancing doesn't reach them unless brought into the module | Yes (it is what keeps R2) |
| Q7 | Order timer per round (off / 30 s / 60 s)? | Off by default, in the rule |
| Q8 | At L7: copy `tools/link/` into the three game branches and add the ownership line to their `CLAUDE.md` | Yes, when we get there |
| Q9 | If 32 common free banks can't be found: all three to 8 MB ROMs? | Yes |
