"""FF2 native: the items' descriptions (SELECT on an item in the menus and shops; docs/ff2-native.md).

Our own English text, in the plain voice of FF2's own item messages ("Medicine that restores HP.",
"A holy cross that lifts curses."), written from what the item does in FF2's data and code
(everything8215/ff2; the values decoded at build time are in the comments of src/rules.s and
src/btl3.s): weapons' elements and monster kinds (0C/80F6 bytes 5-6), their special hits (byte 7),
the spell an item or weapon casts when used in battle (0C/8336), armour's resistances and stat boosts
(0C/8000). Key items are described from what the story's people say about them. Laid out at build
time by dtext.py into the dialogue window's width, five lines at most."""

SHIELD = ' Like every shield, it hinders spellcasting.'
BOW = ' A bow takes both hands.'

DESC = {
    # ---- key items (what the story's people say of them)
    0x01: "Scott's ring, entrusted to you in Finn. They say Scott once chanted words over it and saw "
          "a map of the whole world.",
    0x02: "Minwu's canoe. With it you can cross the lake and rivers, where the land route ends.",
    0x03: "A pass. Without one, no one is let aboard the Great Battleship.",
    0x04: "The rare metal the Empire forges into its weapons and armor. A smith who knows it can "
          "make the same for the rebels.",
    0x05: "Josef's snowcraft. Only with it can you cross the snowfield.",
    0x06: "A king's third lock, the one no thief ever broke. Its sound opens the sealed door of "
          "Castle Kashuon.",
    0x07: "The sacred torch of Kashuon. An ordinary torch cannot hold the Sunfire; this one can.",
    0x08: "The flame that is the symbol of Kashuon. It is hard to control: if it grows too large, "
          "it runs wild and explodes.",
    0x09: "A Dragon Knight's pendant. Its light, reflected in a castle's mirror, once called a "
          "Wyvern to the knights.",
    0x0A: "The last Wyvern egg. Unless it is sunk in the Spring of Life, it will dry up and die.",
    0x0B: "A white mask that lay hidden beneath Castle Finn. It is to be offered to the statue of "
          "the goddess.",
    0x0C: "A black mask from a tiny island in the middle of the sea. It is to be placed upon the "
          "Doppelganger.",
    0x0D: "A rod of crystal, needed to enter the tower. The Leviathan swallows anyone who passes "
          "carrying one.",
    0x0E: "The last Wyvern, hatched in the Spring of Life. It carries its friends through the sky.",

    # ---- consumables (FF2's own words where it has them, filled out)
    0x10: "Medicine that restores HP. Only a little, but it works both on the road and in battle.",
    0x11: "An antidote that neutralizes poison in the body. It cures Venom, the poison that lingers "
          "after a battle.",
    0x12: "A golden needle that turns one who has become stone back to flesh.",
    0x13: "A holy cross that lifts curses.",
    0x14: "A maiden's kiss. It returns one who has been turned into a frog to their true form.",
    0x15: "When someone has forgotten their magic, a jolt on the head with this mallet brings it "
          "back.",
    0x16: "Eye drops that restore the sight of one who has been blinded.",
    0x17: "The down of the immortal bird Phoenix, which brings a fallen ally back to life.",
    0x18: "A miraculous medicine that fully restores both HP and MP.",
    0x19: "A tonic that restores MP, so a spellcaster can keep fighting with magic.",
    0x1A: "Strong medicine that restores far more HP than a Potion.",
    0x1B: "A portable cottage. Rest in it, and by the next morning everyone's HP and MP are fully "
          "restored. It cannot be set up just anywhere.",
    0x1C: "A flute that calls up a tornado when played in battle. It strikes every enemy, and "
          "flying monsters suffer the most.",
    0x1D: "A drum that shakes the earth when beaten in battle. It strikes every enemy, and heavy "
          "monsters suffer the most.",
    0x1E: "Garlic, which the undead cannot abide. Used in battle, it hurts every undead enemy; the "
          "living do not mind it.",
    0x1F: "A unicorn's horn. Used in battle, it cures the whole party of ailments such as Sleep, "
          "Paralysis and Confusion.",
    0x20: "A freezing wind from the far south, sealed in a bottle. Released in battle, it strikes "
          "every enemy with ice.",
    0x21: "The wisdom of sages. Used in battle, it raises one ally's Intelligence to its peak until "
          "the battle ends, making black magic stronger.",
    0x22: "The heart of a saint. Used in battle, it raises one ally's Spirit to its peak until the "
          "battle ends, making white magic stronger.",
    0x23: "The shoes of a swift god. Used in battle, they cast Haste on an ally, who then strikes "
          "more times a turn.",
    0x24: "Sticky spider silk. Used in battle, it casts Slow on the enemies, so they strike fewer "
          "times a turn.",
    0x25: "A bell whose toll casts Silence on the enemies, so they cannot cast spells.",
    0x26: "An hourglass that casts Stop on the enemies and holds them where they stand.",
    0x27: "A grim statue of Death. Used in battle, it casts Fear, and faint-hearted enemies run "
          "away.",
    0x28: "The wine of the god of revelry. One ally who drinks it fights in a frenzy: attack power "
          "rises, evasion falls a little.",
    0x29: "A bottle of acid. Thrown in battle, it burns every enemy, and those weak to poison suffer "
          "the most.",
    0x2A: "Grass whose scent casts Sleep on the enemies.",
    0x2B: "A cool shell. Used in battle, it casts Shell on an ally, who then evades enemy spells "
          "more often.",
    0x2C: "A fang that sows betrayal. Used in battle, it casts Confuse on the enemies, and they "
          "turn on one another.",
    0x2D: "A mirror of mythril. Used in battle, it casts Wall on an ally, which shields them from "
          "enemy spells.",
    0x2E: "A fiery bomb. Thrown in battle, it engulfs every enemy in flames, like the spell Fire.",

    # ---- shields (evasion: byte 3 x skill; resistances: byte 5)
    0x31: "A small round shield. It raises evasion, more so as skill with shields grows." + SHIELD,
    0x32: "A sturdy shield of bronze. It turns aside more blows than a Buckler.",
    0x33: "A shield of mythril, light and strong.",
    0x34: "A shield of gold. It also guards against poison.",
    0x35: "A shield of ice that guards against fire.",
    0x36: "A shield wreathed in flame that guards against ice.",
    0x37: "A shield of diamond that guards against lightning.",
    0x38: "A shield of dragon scales. It guards against fire, ice, lightning and poison, and turns "
          "aside many blows.",
    0x39: "A legendary shield, the best there is. It guards against spells that strike the body and "
          "mind, turn to stone or frog, and kill outright.",

    # ---- knives (light: they hardly hinder spells)
    0x3A: "A small, light knife. Its blade is weak, but it hardly hinders spellcasting.",
    0x3B: "A double-edged dagger, stronger than a knife and still light enough for a spellcaster.",
    0x3C: "A knife of mythril, keen and light.",
    0x3D: "A dagger made for parrying. Held in either hand, it also raises evasion.",
    0x3E: "A knife of the legendary metal orichalcum. It is especially effective against sea "
          "creatures.",
    0x3F: "A cruel knife whose every hit tears the wound deeper, adding to the damage.",
    0x40: "Sharp claws worn on the hand. They are especially effective against monsters that use "
          "magic.",
    # ---- staves
    0x41: "A plain wooden staff. A weak weapon, but light: it hardly hinders spellcasting.",
    0x42: "A heavy iron mace.",
    0x43: "A mace of mythril.",
    0x44: "A mace made to strike down werebeasts. It is especially effective against them.",
    0x45: "A staff steeped in magic. Used in battle, it calls down Thunder on every enemy.",
    0x46: "A heavy staff that lands hard blows.",
    0x47: "A wizard's staff. Used in battle, it casts Clouda. Light enough not to hinder spells.",
    0x48: "A holy staff. Its blows heal instead of wounding, but against the undead it strikes hard.",
    0x49: "A mace set with diamonds. It hits hard and true.",
    # ---- spears
    0x4A: "A light spear made for throwing.",
    0x4B: "A spear of iron.",
    0x4C: "A spear of mythril.",
    0x4D: "A three-pronged spear. It is especially effective against sea creatures.",
    0x4E: "A spear with a demon's power. It is especially effective against flying monsters.",
    0x4F: "A spear wrapped in flame. Its thrusts strike with fire.",
    0x50: "A lance of ice. Its thrusts strike with cold.",
    0x51: "A spear charged with lightning. Used in battle, it strikes every enemy with lightning.",
    0x52: "A holy lance, especially effective against dragons. Used in battle, it casts Holy on "
          "every enemy.",
    # ---- swords
    0x53: "A broad-bladed iron sword.",
    0x54: "A long iron sword. It strikes harder than a Broadsword, though it is harder to aim.",
    0x55: "A sword of mythril, the metal the Empire forges.",
    0x56: "An ancient sword with a curse on its blade: a hit may curse the enemy. It is hard to aim.",
    0x57: "A sword whose hits may put the enemy to sleep. It is hard to aim.",
    0x58: "A light sword shaped like a wing. It is especially effective against flying monsters.",
    0x59: "A blade that drinks blood: each hit takes HP from the enemy and gives it to the wielder. "
          "The undead turn it back on its owner.",
    0x5A: "A sword with the power of the earth. It is especially effective against heavy monsters.",
    0x5B: "A sword wrapped in flame. It strikes with fire.",
    0x5C: "A sword of ice. It strikes with cold.",
    0x5D: "A sword made to defend as much as to strike. It also raises evasion.",
    0x5E: "A sword that shines like the sun. It is especially effective against the undead.",
    0x5F: "The legendary holy sword. It strikes with every element, and is deadly to the undead, "
          "werebeasts, dragons, mages and giants.",
    0x60: "A legendary blade, sharp and true beyond any other, and no hindrance to spells. Used in "
          "battle, it casts Haste on the whole party.",
    # ---- axes
    0x61: "An axe of iron, heavier than a sword.",
    0x62: "A great battle axe.",
    0x63: "An axe of mythril.",
    0x64: "An axe forged with a demon's power.",
    0x65: "An axe for slaying ogres. It is especially effective against giants.",
    0x66: "An axe dripping with poison. Its hits may leave the enemy with Venom.",
    0x67: "An axe carved with runes, especially effective against monsters that use magic. Used in "
          "battle, it casts Fog, and enemies forget their spells.",
    # ---- bows
    0x68: "A simple bow." + BOW,
    0x69: "A long bow, stronger than a simple one." + BOW,
    0x6A: "A bow of mythril." + BOW,
    0x6B: "A bow whose arrows may blind the enemy. It is hard to aim." + BOW,
    0x6C: "A bow whose arrows burst into flame. It strikes with fire." + BOW,
    0x6D: "A bow whose arrows are tipped with ice. It strikes with cold." + BOW,
    0x6E: "A deadly bow: its arrows do little damage, but may kill outright." + BOW,
    0x6F: "A legendary bow of great power and aim. Used in battle, it casts Berserk on the whole "
          "party." + BOW,

    # ---- helmets (weight lowers evasion; heavy armour hinders spells)
    0x70: "A simple cap of leather.",
    0x71: "A helm of bronze.",
    0x72: "A helm of mythril.",
    0x73: "A huge helm made for a giant. It raises Strength, but it is heavy.",
    0x74: "A helm wreathed in flame that guards against ice.",
    0x75: "A helm of diamond that guards against lightning.",
    0x76: "The helm of the Genji, very strong. It guards against spells that turn to stone or frog, "
          "but it is heavy and hinders spellcasting.",
    0x77: "A twisted headband. It raises Strength and steadies the mind against spells such as "
          "Sleep and Confuse.",
    0x78: "A golden hairpin. It raises Agility, guards against lightning and does not hinder spells.",
    0x79: "A ribbon with a mysterious power. It guards against every element and ailment, and does "
          "not hinder spells.",
    # ---- body armour
    0x7A: "Ordinary clothes. They hardly protect at all.",
    0x7B: "Armor of hard leather.",
    0x7C: "Armor of bronze. Heavy, it lowers evasion and hinders spellcasting.",
    0x7D: "Armor of mythril.",
    0x7E: "Armor of gold. It also guards against poison.",
    0x7F: "The heavy armor of a knight.",
    0x80: "Armor wreathed in flame. It guards against fire.",
    0x81: "Armor of ice. It guards against ice.",
    0x82: "Armor of diamond. It guards against lightning.",
    0x83: "Armor of dragon scales. It guards against fire, ice, lightning and poison.",
    0x84: "The armor of the Genji, the strongest there is. It guards against Death, but it is very "
          "heavy and hinders spellcasting.",
    0x85: "A breastplate of copper. It protects only the chest, but it is light and hardly hinders "
          "spells.",
    0x86: "A breastplate of silver. Light, and hardly a hindrance to spells.",
    0x87: "A breastplate set with rubies. Light, and hardly a hindrance to spells.",
    0x88: "A breastplate of gold. Light, and hardly a hindrance to spells.",
    0x89: "A breastplate of diamond, as strong as diamond armor and far lighter.",
    0x8A: "A robe of white magic. It raises Spirit, guards against spells on the body and mind, and "
          "does not hinder spells.",
    0x8B: "A robe of black magic. It raises Intelligence, guards against fire, ice, lightning and "
          "poison, and does not hinder spells.",
    0x8C: "A sash that raises Strength. It also guards against spells that strike the body.",
    0x8D: "A black garb that weighs nothing. It raises Agility and guards against spells that turn "
          "to stone or frog.",
    # ---- gloves
    0x8E: "Gloves of leather.",
    0x8F: "Gauntlets of bronze.",
    0x90: "Gauntlets of mythril.",
    0x91: "A thief's gauntlets. They raise Agility.",
    0x92: "A giant's gauntlets. They raise Strength, but they are heavy.",
    0x93: "Gauntlets of ice that guard against fire.",
    0x94: "Gauntlets of diamond that guard against lightning.",
    0x95: "The gauntlets of the Genji. They steady the mind against spells such as Sleep and "
          "Confuse.",
    0x96: "A ring that wards off Death. It does not hinder spells.",
    0x97: "A wristband that raises Strength. It also guards against poison.",

    # ---- spell books (what the spell does; it grows with use)
    0x98: "Teaches Fire, black magic that burns the enemy with flame.",
    0x99: "Teaches Thunder, black magic that strikes the enemy with lightning.",
    0x9A: "Teaches Blizzard, black magic that strikes the enemy with ice.",
    0x9B: "Teaches Clouda, black magic that wraps the enemy in a poisonous cloud.",
    0x9C: "Teaches Drain, which steals the enemy's HP for the caster. It works in reverse on the "
          "undead.",
    0x9D: "Teaches Aspir, which steals the enemy's MP for the caster.",
    0x9E: "Teaches Flare, black magic of pure destructive force that no element can resist.",
    0x9F: "Teaches Sleep, which puts the enemy to sleep.",
    0xA0: "Teaches Stun, which paralyzes the enemy.",
    0xA1: "Teaches Stop, which holds the enemy where it stands.",
    0xA2: "Teaches Confuse, which makes the enemy attack its own side.",
    0xA3: "Teaches Blind, which robs the enemy of its sight.",
    0xA4: "Teaches Curse, which weakens the enemy's attack and defense.",
    0xA5: "Teaches Toad, which turns the enemy into a frog.",
    0xA6: "Teaches Break, which turns the enemy to stone.",
    0xA7: "Teaches Death, which kills the enemy outright.",
    0xA8: "Teaches Dejon, which banishes the enemy to another dimension.",
    0xA9: "Teaches Berserk, which raises an ally's attack power.",
    0xAA: "Teaches Haste, which lets an ally strike more times a turn.",
    0xAB: "Teaches Aura, which makes an ally's weapon strike harder at certain kinds of monster: "
          "more kinds as it grows.",
    0xAC: "Teaches Cure, white magic that restores HP. It hurts the undead.",
    0xAD: "Teaches Raise, which brings a fallen ally back to life. It destroys the undead.",
    0xAE: "Teaches Basuna, which cures ailments that last only through a battle: Poison and Sleep "
          "at first, Paralysis and Confusion as it grows.",
    0xAF: "Teaches Esuna, which cures lasting ailments: Blind and Venom at first, Toad and Stone as "
          "it grows.",
    0xB0: "Teaches Barrier, which guards an ally against the elements.",
    0xB1: "Teaches Blink, which helps an ally evade attacks.",
    0xB2: "Teaches Protes, which raises an ally's defense.",
    0xB3: "Teaches Shell, which helps an ally evade enemy spells.",
    0xB4: "Teaches Wall, which shields an ally from enemy spells.",
    0xB5: "Teaches Dispel, which strips away the enemy's resistances.",
    0xB6: "Teaches Minimum, which shrinks the enemy so it can barely hurt anyone.",
    0xB7: "Teaches Silence, which keeps the enemy from casting spells.",
    0xB8: "Teaches Anti, which drains away the enemy's MP.",
    0xB9: "Teaches Fog, which makes the enemy forget its magic.",
    0xBA: "Teaches Slow, which makes the enemy strike fewer times a turn.",
    0xBB: "Teaches Change, which swaps the caster's HP and MP with the target's.",
    0xBC: "Teaches Fear, which frightens the enemy into running away.",
    0xBD: "Teaches Holy, which strikes the enemy with holy light.",
    0xBE: "Teaches Teleport. In a dungeon it carries the party straight out; in battle it sends an "
          "enemy away.",
    0xBF: "Teaches Ultima, the ultimate magic, sealed away long ago.",
}


def blob(enc, widths, rom=None):
    """-> (the bank's bytes from $4000: 256 pointers, then the texts), every text one page in the condensed letters"""
    import dtext
    L = dtext.Layout(rom, enc, widths)
    out = bytearray(512)
    bad = []
    for i in range(256):
        t = DESC.get(i)
        if not t:
            out[2 * i:2 * i + 2] = b'\x00\x00'
            continue
        b = L.encode(t, [])
        if 0x0C in b or len(b) > 160:
            bad.append('item %02X: %d bytes, %d pages: %s' % (i, len(b), b.count(0x0C) + 1, t))
            continue
        a = 0x4000 + len(out)
        out[2 * i:2 * i + 2] = bytes([a & 0xFF, a >> 8])
        out += b
    assert not bad, '\n'.join(bad)
    assert len(out) <= 0x4000
    return bytes(out)
