"""FF3 native engine: the chest messages' grammar (owner, 2026-12-07): "Inside the chest, there was a Potion!",
"... there was an Ether!", "... there were Wooden Arrows!", "... there was 500 Gil!", "... there was Excalibur!".

Every item and spell gets a class, stored in byte 30 of its dialogue copy in NAME_BANK ($6000 + 32 id + 30;
names take at most 23 bytes there): 0 "was a", 1 "was an", 2 "were", 3 "was". Text code {23:00} prints it
(text.s) before the item's name ({02}), which keeps the casing it has everywhere else.

The classes: plural names "were"; proper and unique names, mass nouns (armour: ... Armor / Mail / Garb) and spells (FF3's chests hold spells
too: Fira, Quake, ...) "was" with no article; the rest "a" or, before a vowel sound, "an". The names below are
checked against the user's ROM: the build stops if one is missing, so a changed name cannot pass unnoticed.
The words are ours (the English insert's chest texts are replaced: CHEST_TEXT)."""
import text

WAS_A, WAS_AN, WERE, WAS = 0, 1, 2, 3
WORDS = ('was a', 'was an', 'were', 'was')

PLURAL = ('Bare Hands', 'Kaiser Knuckles', 'Wooden Arrows', 'Holy Arrows', 'Iron Arrows', 'Thunder Arrows',
          'Fire Arrows', 'Ice Arrows', 'Medusa Arrows', "Yoichi's Arrows", 'Clothes', 'Mythril Gauntlets',
          "Thief's Gauntlets", 'Diamond Gauntlets', 'Genji Gauntlets', 'Crystal Gauntlets', 'Eye Drops')
# the legendary blades, things named after someone, the one-of-a-kind treasures, mass nouns
PROPER = ('Tyrfing', 'Ashura', 'Kotetsu', 'Kiku-ichimonji', 'Excalibur', 'Masamune', 'Ragnarok', 'Orichalcum',
          'Harp of Madora', "Lamia's Harp", "Loki's Harp", "Yoichi's Bow", "Nept's Eye", 'Gear of Time',
          'Fang of Wind', 'Fang of Fire', 'Fang of Water', 'Fang of Earth', "Noah's Lute", "Little People's Bread",
          "Zeus's Wrath", "Bacchus's Wine", "Lilith's Kiss", 'Wrath of the Gods', "Chocobo's Wrath")
# mass nouns by their last word: "there was Mythril Armor!", not "a Mythril Armor"
MASS_ENDINGS = (' Armor', ' Mail', ' Garb')
# a vowel letter read with a consonant sound
A_BEFORE_VOWEL = ('Eureka Key',)
SPELLS = 0xC8                   # ids $C8-$FF: the spells

# the chest messages (t8200 ids), laid out for the GB window by hand: the name on a line of its own from
# column 1, as NAME_BANK's dialogue copy is laid out (a long one breaks onto a fourth line, or the next page)
CHEST_TEXT = {
    0x59: 'Inside the chest,\nthere {23:00}\n{02}!',
    0x02: 'Inside the chest,\nthere {23:00}\n{02}!\fSuddenly, monsters\nappeared!!',
    0x01: 'Inside the chest,\nthere was\n{03} Gil!',
    0x76: 'In a place like\nthis, there {23:00}\n{02}!',          # (hidden treasures)
}


def plain(rom, i):
    import strategy
    return strategy.plain(text.item_name(rom, i).lstrip(b'\xff'))


def classes(rom):
    """[class] x 256; asserts every listed name is in the ROM"""
    names = [plain(rom, i) for i in range(256)]
    for n in PLURAL + PROPER + A_BEFORE_VOWEL:
        assert n in names, 'chestgr: no item named %r in this ROM' % n
    out = []
    for i, n in enumerate(names):
        if n in PLURAL: c = WERE
        elif i >= SPELLS or n in PROPER or n.endswith(MASS_ENDINGS) or not n[:1].isalpha(): c = WAS
        elif n[0] in 'AEIOU' and n not in A_BEFORE_VOWEL: c = WAS_AN
        else: c = WAS_A
        out.append(c)
    return out


def check(rom):
    """the texts as they would read (a check / listing): one line per item"""
    cl = classes(rom)
    return ['%02X %s %s' % (i, WORDS[c], plain(rom, i)) for i, c in enumerate(cl)]


if __name__ == '__main__':
    import sys, data
    print('\n'.join(check(data.Rom(sys.argv[1]))))
