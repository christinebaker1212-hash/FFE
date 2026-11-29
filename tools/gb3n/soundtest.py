"""FF3 native engine: the Sound Test's song names (owner, 2026-11-29: "Pull them from Zophar's Domain").
The titles are those of Zophar's Domain's FF3 NSF set (zophar.net/music/nintendo-nes-nsf/final-fantasy-iii:
ripped by Ben Parnell, tagged by Warpstar), by NSF track; FF3's song numbers map to the tracks as
sndcmp.py track_of (tracks 1-43 = songs $00-$2A, 44-53 = $37-$40, 54-64 = $2B-$35, 65 = $36; each
checked: FF3's driver in the NSF and ours identical from the song's start). Names only: no music data."""
import re
import text

N_SONGS = 65                                  # FF3's songs $00-$40 (3B/8999's four tables)

ZOPHAR = (                                    # FF3 song $00-$40 -> its title
    'Resting at the Inn',                                          # $00 (NSF track 1)
    'The Prelude (Prelude)',                                       # $01 (NSF track 2)
    'Crystal Cave (Into the Crystal Cave)',                        # $02 (NSF track 3)
    'Elia, the Maiden of Water',                                   # $03 (NSF track 4)
    'Lute of Noah',                                                # $04 (NSF track 5)
    'Return of the Warrior',                                       # $05 (NSF track 6)
    'Town of Water (Town of Alm)',                                 # $06 (NSF track 7)
    'Fanfare (Victory Fanfare)',                                   # $07 (NSF track 8)
    'Chocobos! (Chocobo Theme)',                                   # $08 (NSF track 9)
    "Good Ol' Fellows (Four Old Men's Theme)",                     # $09 (NSF track 10)
    'Go Above the Clouds! (The Enterprise Flies Through the Sky)', # $0A (NSF track 11)
    'Cute Little Tozas (Village of Little People, Tozas)',         # $0B (NSF track 12)
    "Jinn, the Fire (Jinn's Curse)",                               # $0C (NSF track 13)
    'Living Forest',                                               # $0D (NSF track 14)
    'Hazardous Short Music 3',                                     # $0E (NSF track 15)
    'Beneath the Horizon (Undersea Shrine)',                       # $0F (NSF track 16)
    'Time Remains (Village of the Ancients)',                      # $10 (NSF track 17)
    "Vegies of Geasal (Geasal's Vegetables)",                      # $11 (NSF track 18)
    'In the Covert Town (Hidden Village of Falgabard)',            # $12 (NSF track 19)
    'The Requiem (Requiem)',                                       # $13 (NSF track 20)
    'Opening Theme',                                               # $14 (NSF track 21)
    'Deep Under the Water (Submarine Nautilus)',                   # $15 (NSF track 22)
    'Shrine of Nept',                                              # $16 (NSF track 23)
    'Item Get',                                                    # $17 (NSF track 24)
    'Garuda Defeat',                                               # $18 (NSF track 25)
    'Big Chocobo! (Fat Chocobo Discovered)',                       # $19 (NSF track 26)
    'Swift Twist',                                                 # $1A (NSF track 27)
    "Good Morning! (Une's Morning Exercise)",                      # $1B (NSF track 28)
    "Dancer's Dance",                                              # $1C (NSF track 29)
    'The Dungeon (Dungeon)',                                       # $1D (NSF track 30)
    'Eternal Wind',                                                # $1E (NSF track 31)
    'My Home Town (Hometown of Ur)',                               # $1F (NSF track 32)
    'Battle 1',                                                    # $20 (NSF track 33)
    'The Way to the Top (The Road to the Mountain Top)',           # $21 (NSF track 34)
    'Sailing Enterprise (The Enterprise Goes Out to the Sea)',     # $22 (NSF track 35)
    'The Invincible (Giant Battleship Invincible)',                # $23 (NSF track 36)
    'Tower of Owen',                                               # $24 (NSF track 37)
    'The Crystal Tower',                                           # $25 (NSF track 38)
    'Let Me Know the Truth (House of Doga and Une)',               # $26 (NSF track 39)
    'Forbidden Land (Forbidden Land Eureka)',                      # $27 (NSF track 40)
    'This is the Last Battle (Last Battle) -3-',                   # $28 (NSF track 41)
    'The Dark Crystals',                                           # $29 (NSF track 42)
    'Battle 2',                                                    # $2A (NSF track 43)
    'Parting with a Companion',                                    # $2B (NSF track 54)
    'Added Companion',                                             # $2C (NSF track 55)
    'Hazardous Short Music 2',                                     # $2D (NSF track 56)
    'Salonia (Megalopolis of Salonia)',                            # $2E (NSF track 57)
    'The Boundless Ocean',                                         # $2F (NSF track 58)
    'Fall (sound effect)',                                         # $30 (NSF track 59)
    'Danger (sound effect)',                                       # $31 (NSF track 60)
    'Shattering (sound effect)',                                   # $32 (NSF track 61)
    'Applause (sound effect)',                                     # $33 (NSF track 62)
    'Boo (sound effect)',                                          # $34 (NSF track 63)
    'Bahamut Flies About (sound effect)',                          # $35 (NSF track 64)
    'Crystal Room',                                                # $36 (NSF track 65)
    'The Everlasting World (Ending Theme) -2-',                    # $37 (NSF track 44)
    'Castle of Hain',                                              # $38 (NSF track 45)
    'Chocobo Forest',                                              # $39 (NSF track 46)
    "Let's Play the Piano Again! (Piano Practice 2)",              # $3A (NSF track 47)
    'The Everlasting World (Ending Theme) -3-',                    # $3B (NSF track 48)
    'The Everlasting World (Ending Theme) -1-',                    # $3C (NSF track 49)
    'Hazardous Short Music 1',                                     # $3D (NSF track 50)
    'This is the Last Battle (Last Battle) -1-',                   # $3E (NSF track 51)
    'This is the Last Battle (Last Battle) -2-',                   # $3F (NSF track 52)
    "Let's Play the Piano! (Piano Practice 1)",                    # $40 (NSF track 53)
)


STRINGS = {'ex_t_ex': 'Extras', 'ex_t_st': 'Sound Test', 'ex_t_bs': 'Bestiary', 'ex_song': 'Song',
           'ex_of': ' / %d' % N_SONGS, 'ex_now': 'Now playing', 'ex_h0': 'Control Pad: song',
           'ex_h1': 'A Button: play', 'ex_h2': 'B Button: back', 'ex_blank': ' ' * 15}
NAME_W = 127                                  # bst.s: columns 3-18 of the small font


def names(rom=None):
    return list(ZOPHAR)


def lines(name, width=None):
    """a title in rows of the small font: the title, then its other name (in brackets) on rows of
    its own, each word-wrapped to NAME_W pixels (3 rows at most: bst.s rows 6-8)"""
    import ui
    width = width or NAME_W
    def wrap(s):
        out = ['']
        for w in s.split(' '):
            t = (out[-1] + ' ' + w).strip()
            if ui.width(text.encode(t)) <= width: out[-1] = t
            else: out.append(w)
        return out
    m = re.match(r'(.*?) (\(.*\))( -\d-)?$', name)   # (a part number stays with the title)
    rows = wrap(m.group(1) + (m.group(3) or '')) + wrap(m.group(2)) if m else wrap(name)
    assert len(rows) <= 3, name
    return rows


def encoded(name):
    """ui.s u_text's string: the rows joined by {01} (a second line follows)"""
    return b'\x01'.join(bytes(text.encode(r)) for r in lines(name))


def song_data():
    """the titles for bst.s (bank CODE10, read with u_fstrb): rows joined by {01}"""
    import ui
    return ui.strtab('U_SONGN', [encoded(n) for n in names()])


def code_data(rom):
    z = lambda w: ', '.join('$%02X' % c for c in text.encode(w)) + ', 0'
    ns = names(rom)
    out = 'st_names:\n' + ''.join('    dw sndn_%d\n' % k for k in range(N_SONGS))
    for k, n in enumerate(ns):
        out += 'sndn_%d: db %s\n' % (k, z(lines(n, 15 * 8 - 1)[0][:16]))
    for k, v in STRINGS.items():
        out += '%s: db %s\n' % (k, z(v))
    fr = rom.b(0x7E, 0xDCF2, 8)                 # the hand's frame (as menu.py MD_HAND: tiles $10-)
    cv = lambda a: ((a & 3) + 4) | 8 | ((a & 0x40) >> 1) | ((a & 0x80) >> 1)
    hand = bytes((v + 0x10) & 0xFF if k % 2 == 0 else cv(v) for k, v in enumerate(fr))
    out += 'EX_HAND: db %s\n' % ', '.join('$%02X' % v for v in hand)
    return out + song_data()


if __name__ == '__main__':
    for k, n in enumerate(names()): print('%02X %s' % (k, ' / '.join(lines(n))))
