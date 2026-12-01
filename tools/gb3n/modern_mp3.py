"""FF3's "Modern MP" option (owner, 2026-12-01: "adapt your own Modern MP system based on the information
that was used for FF1's"): one pool of MP per member, a cost per spell. Built only from FF1's Modern MP
data already in the repository (tools/gbn/modern_mp.py: Dawn of Souls costs, taken once from the
FINAL FANTASY wiki) and FF3's own spells / job tables from the user's ROM. No outside data.

  - an FF3 spell with the same effect as an FF1 spell costs that spell's Dawn of Souls cost (matched by
    effect, not name: e.g. Teleport = EXIT, Kill / Dejon = RUB, Bio = BANE, Reflect = WALL);
  - any other spell, summons included, costs the average of FF1's spells of its level (FF1's level
    weights, made by modern_mp.tables(): 4 6 11 11 21 23 32 40);
  - a member's max MP = the sum over levels of FF3's max charges for that level x the level's weight,
    capped at 999 (src/mpx.s works it out from FF3's own numbers, so job changes and level ups follow
    FF3's rules).
FF3's spells are $C8-$FF: level 8 first, seven a level (three black, three white, a summon)."""
import os, importlib.util
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'gbn', 'modern_mp.py')
_s = importlib.util.spec_from_file_location('ff1_modern_mp', _p)     # FF1's data (read only; not on
modern_mp = importlib.util.module_from_spec(_s)                     #   sys.path: FF1's modules would
_s.loader.exec_module(modern_mp)                                    #   shadow this project's)

FF1 = dict(zip(modern_mp.NES_NAMES, modern_mp.COSTS))
WEIGHTS = list(modern_mp.tables()[8:16])            # levels 1-8

# FF3 spell (English name in this project's script, its level) -> the FF1 spell with the same effect,
# or None (the level's average); the build checks each name against the user's ROM
SPELLS = [
    # level 8 ($C8-$CE)
    ('Flare', 'NUKE'), ('Death', 'XXXX'), ('Meteor', None), ('Tornado', None), ('Arise', 'LIF2'),
    ('Holy', 'FADE'), ('Bahamut', None),
    # level 7 ($CF-$D5)
    ('Quake', 'QAKE'), ('Breakga', 'BRAK'), ('Drain', None), ('Curaga', 'CUR4'), ('Esuna', None),
    ('Reflect', 'WALL'), ('Leviathan', None),
    # level 6 ($D6-$DC)
    ('Firaga', 'FIR3'), ('Bio', 'BANE'), ('Dejon', 'RUB'), ('Aeroga', None), ('Stona', 'SOFT'),
    ('Haste', 'FAST'), ('Catastrophe', None),
    # level 5 ($DD-$E3)
    ('Thundaga', 'LIT3'), ('Kill', 'RUB'), ('Erase', 'XFER'), ('Curada', 'CUR3'), ('Raise', 'LIFE'),
    ('Protes', 'FOG'), ('Hyper', None),
    # level 4 ($E4-$EA)
    ('Break', 'BRAK'), ('Blizzaga', 'ICE3'), ('Shade', None), ('Libra', None), ('Confuse', 'CONF'),
    ('Silence', 'MUTE'), ('Heatra', None),
    # level 3 ($EB-$F1)
    ('Fira', 'FIR2'), ('Blizzara', 'ICE2'), ('Thundara', 'LIT2'), ('Cura', 'CUR2'), ('Teleport', 'EXIT'),
    ('Blindna', 'LAMP'), ('Spark', None),
    # level 2 ($F2-$F8)
    ('Thunder', 'LIT'), ('Poison', None), ('Blind', 'DARK'), ('Aero', None), ('Toad', None),
    ('Minimum', None), ('Icen', None),
    # level 1 ($F9-$FF)
    ('Fire', 'FIRE'), ('Blizzard', 'ICE'), ('Sleep', 'SLEP'), ('Cure', 'CURE'), ('Poisona', 'PURE'),
    ('Sight', None), ('Escape', None),
]
assert len(SPELLS) == 56


def level(i):
    """spell index 0-55 ($C8 + i) -> its level 1-8"""
    return 8 - i // 7


def costs():
    """[(FF3 name, level, cost, source)] in spell order $C8-$FF"""
    out = []
    for i, (name, ff1) in enumerate(SPELLS):
        lv = level(i)
        out.append((name, lv, FF1[ff1] if ff1 else WEIGHTS[lv - 1], ff1 or 'level %d average' % lv))
    return out


def check(names):
    """names: the ROM's spell names ($C8-$FF, icons and padding stripped); the table must match them"""
    for i, (name, _) in enumerate(SPELLS):
        assert names[i].startswith(name), 'modern_mp3: spell $%02X is %r in the ROM, %r here' % (0xC8 + i, names[i], name)


def blob():
    """the bank's data: 56 costs ($C8-$FF order), then the eight level weights"""
    return bytes(c for _, _, c, _ in costs()) + bytes(WEIGHTS)


if __name__ == '__main__':
    print('weights', WEIGHTS)
    for i, (n, lv, c, src) in enumerate(costs()):
        print('$%02X L%d %-12s %3d  (%s)' % (0xC8 + i, lv, n, c, src))
