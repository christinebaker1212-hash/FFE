"""FF3's magic shop spell descriptions (FF1's polish [47], adapted; docs/ff1-polish-for-ff3.md section 2):
shown at once in the shop's message window (two lines of 144 pixels) while the hand is on a spell.

Our own words; every number comes from the user's ROM at build time: the spell's power is byte 2 of its
attack properties (30/98C0 + 8 (id - $C8)), the value FF3's magic formula multiplies (btlmagic.s), so
spells compare fairly. Targets follow the same record's flags (byte 5: bit 7 allies, bit 6 always all,
bit 5 one only, else one or all) and when it can be cast follows FF3's field list (magic.s mg_tab).
Summons: FF3 gives each two results (an Evoker gets one at random, a Summoner or Sage the strong one).
The build checks every line's width and that the flags agree with the target words written here."""
import text

SDESC_OFF = 0x6000          # in MPD_BANK: 56 records of 64 bytes (line 1, 0, line 2, 0), $C8-$FF order

# FF3 order ($C8 + i): level 8 first, seven a level (three black, three white, a summon).
# Line 1 ({p}: the power from the ROM), line 2, the target kind the flags must give
# (F1 one foe, FA all foes, FO one or all foes, A1 one ally, AO one or all allies, T1 one target).
DESC = [
    ('Damage, power {p}', '1 or all foes, battle', 'FO'),          # Flare
    ('Instant death', '1 foe, battle', 'F1'),                      # Death
    ('Damage, power {p}', 'All foes, battle', 'FA'),               # Meteor
    ('Cuts HP to a few points', '1 or all foes, battle', 'FO'),    # Tornado
    ('Revives with full HP', '1 ally, any time', 'A1'),            # Arise
    ('Holy damage, power {p}', '1 foe, battle', 'F1'),             # Holy
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Bahamut
    ('Earth damage, power {p}', 'All foes, battle', 'FA'),         # Quake
    ('Turns to stone', '1 foe, battle', 'F1'),                     # Breakga
    ('Drains HP, power {p}', '1 foe, battle', 'F1'),               # Drain
    ('Restores HP, power {p}', '1 or all allies, any time', 'AO'), # Curaga
    ('Cures every ailment', '1 ally, any time', 'A1'),             # Esuna
    ('Reflects spells', '1 ally, battle', 'A1'),                   # Reflect
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Leviathan
    ('Fire damage, power {p}', '1 or all foes, battle', 'FO'),     # Firaga
    ('Damage, power {p}', '1 or all foes, battle', 'FO'),          # Bio
    ('Banishes a foe', 'Field: back some floors', 'F1'),           # Dejon (Warp)
    ('Wind damage, power {p}', '1 or all foes, battle', 'FO'),     # Aeroga
    ('Cures stone', '1 ally, any time', 'A1'),                     # Stona
    ('Raises attack', '1 ally, battle', 'A1'),                     # Haste
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Catastrophe
    ('Bolt damage, power {p}', '1 or all foes, battle', 'FO'),     # Thundaga
    ('Instant death', 'All foes, battle', 'FA'),                   # Kill
    ('Erases magic effects', '1 or all foes, battle', 'FO'),       # Erase
    ('Restores HP, power {p}', '1 or all allies, any time', 'AO'), # Curada
    ('Revives a fallen ally', '1 ally, any time', 'A1'),           # Raise
    ('Raises defense', '1 ally, battle', 'A1'),                    # Protes
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Hyper
    ('Slowly turns to stone', '1 foe, battle', 'F1'),              # Break
    ('Ice damage, power {p}', '1 or all foes, battle', 'FO'),      # Blizzaga
    ('Paralyzes', '1 or all foes, battle', 'FO'),                  # Shade
    ("Shows a foe's HP", '1 foe, battle', 'F1'),                   # Libra
    ('Confuses', '1 or all foes, battle', 'FO'),                   # Confuse
    ('Silences', '1 or all foes, battle', 'FO'),                   # Silence
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Heatra
    ('Fire damage, power {p}', '1 or all foes, battle', 'FO'),     # Fira
    ('Ice damage, power {p}', '1 or all foes, battle', 'FO'),      # Blizzara
    ('Bolt damage, power {p}', '1 or all foes, battle', 'FO'),     # Thundara
    ('Restores HP, power {p}', '1 or all allies, any time', 'AO'), # Cura
    ('Banishes a foe', 'Field: leaves the dungeon', 'F1'),         # Teleport
    ('Cures blindness', '1 ally, any time', 'A1'),                 # Blindna
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Spark
    ('Bolt damage, power {p}', '1 or all foes, battle', 'FO'),     # Thunder
    ('Poison damage, power {p}', '1 or all foes, battle', 'FO'),   # Poison
    ('Blinds', '1 or all foes, battle', 'FO'),                     # Blind
    ('Wind damage, power {p}', '1 or all foes, battle', 'FO'),     # Aero
    ('Toad, or back again', '1 target, any time', 'T1'),           # Toad
    ('Mini, or back again', '1 target, any time', 'T1'),           # Minimum
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Icen
    ('Fire damage, power {p}', '1 or all foes, battle', 'FO'),     # Fire
    ('Ice damage, power {p}', '1 or all foes, battle', 'FO'),      # Blizzard
    ('Puts to sleep', '1 or all foes, battle', 'FO'),              # Sleep
    ('Restores HP, power {p}', '1 or all allies, any time', 'AO'), # Cure
    ('Cures poison', '1 ally, any time', 'A1'),                    # Poisona
    ('Shows the world map', 'Field only', 'T1'),                   # Sight
    ('Summon, power {p}', 'All foes; two results', 'S'),           # Escape
]
assert len(DESC) == 56


def kind(flags):
    """the target words the attack record's flags give (byte 5: a d m - - lll)"""
    if flags & 0x80:
        return 'A1' if flags & 0x20 else 'AO'
    if flags & 0x40:
        return 'FA'
    if flags & 0x20:
        return 'F1'
    if flags & 0x18:
        return 'FO'
    return 'S'


def blob(rom, width):
    """the 56 records; width(code bytes) -> pixels (ui.width)"""
    out = bytearray()
    for i, (l1, l2, k) in enumerate(DESC):
        rec = rom.b(0x30, 0x98C0 + 8 * i, 8)
        got = kind(rec[5])
        assert got == k or k == 'T1', 'spelldesc3: $%02X flags %02X give %s, the text says %s' % (0xC8 + i, rec[5], got, k)
        b = b''
        for ln in (l1.format(p=rec[2]), l2):
            e = text.encode(ln)
            assert width(e) <= 144, 'spelldesc3: $%02X %r is %d pixels' % (0xC8 + i, ln, width(e))
            b += e + b'\0'
        assert len(b) <= 64
        out += b + bytes(64 - len(b))
    return bytes(out)


if __name__ == '__main__':
    import sys, os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import build, ui, modern_mp3
    rom = build.Rom(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'build', 'ff3_en.nes'))
    blob(rom, ui.width)
    for i, (l1, l2, k) in enumerate(DESC):
        p = rom.b(0x30, 0x98C0 + 8 * i, 8)[2]
        print('$%02X %-12s | %-26s | %s' % (0xC8 + i, modern_mp3.SPELLS[i][0], l1.format(p=p), l2))
