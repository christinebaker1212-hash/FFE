"""How an item's name reads after "there was / were" in the native port's chest messages (owner,
2026-12-07): "Inside the chest, there was a Potion!", "... was an Ether!", "... were Eye Drops!",
"... was Excalibur!", "... was 500 Gil!". The names keep their own casing (the ROM's names, as every
menu shows them); this decides the verb and the article only.

Forms (one byte per item id, NAME_GRAM in the names bank; src/dlg.s code $06):
  0  "was a "     a singular countable item
  1  "was an "    the same before a vowel sound
  2  "were "      a plural name (Eye Drops, Hermes Shoes, the gloves and gauntlets, Clothes)
  3  "was "       a unique or proper name (Excalibur, Egil's Torch) or a mass noun (Garlic, armour)
  + 4 (build.py chest_grammar): the name too wide to follow on the same line: it goes on the next one
  (src/dlg.s code $08)"""
import re

A, AN, WERE, WAS = 0, 1, 2, 3
WORDS = ('was a ', 'was an ', 'were ', 'was ')      # (as src/dlg.s writes them)

PLURAL_ENDS = ('Gauntlets', 'Gloves', 'Shoes', 'Drops', 'Clothes', 'Hands')
# unique / proper names and mass nouns: no article
NO_ARTICLE = {
    'Mythril', 'Sunfire', "Goddess's Bell", "Egil's Torch", 'Garlic', "Sage's Wisdom", 'Spider Silk',
    'Sleep Grass', 'Hellfire', "Bacchus's Wine", 'Finn', 'Orichalcum', 'Excalibur', 'Masamune',
    'Defender', 'Icebrand', "Yoichi's Bow", 'Black Garb',
}
NO_ARTICLE_ENDS = (' Armor',)          # (armour is a mass noun: "there was Bronze Armor")
AN_EXCEPT = {'Unicorn Horn'}           # (a vowel letter, a consonant sound)
AN_EXTRA = {'Hourglass'}               # (a silent h)


def plain(name):
    """the name without FF2's icon codes ([6E]..[75])"""
    return re.sub(r'\[[0-9A-F]{2}\]', '', name).strip()


def form(name):
    n = plain(name)
    if not n: return A
    if n.endswith(PLURAL_ENDS): return WERE
    if n in NO_ARTICLE or n.endswith(NO_ARTICLE_ENDS): return WAS
    if n in AN_EXTRA: return AN
    if n[0] in 'AEIOU' and n not in AN_EXCEPT: return AN
    return A


def table(names):
    """names: [{'id', 'en'}] (script/ff2/names.json) -> 256 bytes"""
    t = bytearray(256)
    for e in names: t[e['id']] = form(e['en'])
    return bytes(t)


if __name__ == '__main__':
    import json, os
    L = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'script', 'ff2', 'names.json')))
    words = ['was a', 'was an', 'were', 'was']
    for e in L[1:192]:
        print('%3d  there %s %s!' % (e['id'], words[form(e['en'])], plain(e['en'])))
