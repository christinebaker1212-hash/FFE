"""FF3 native engine: what each item does, shown by Select on an item (owner, 2026-12-03: "accurate, not too
terse, with some personality ... explains the technical without getting too technical").

Our own words; FF3 has no item descriptions. One entry per item id: (id, text, claims). The stat rows (Attack /
Hit rate, Defense / Evasion rate / Magic defense, stat bonuses) and the jobs are made from the ROM by
itemdesc.py, so the text leaves numbers to them. {Name} is an item or spell name as the ROM spells it (drawn
with its icon).

Every claim is checked against the user's ROM at build time (itemdesc.py check); the build stops on a mismatch:
  el:E        a weapon's attack carries element E (30/9400 + 8 id, byte 0)
  noel        a weapon's attack carries no element (byte 0 & $FC = 0)
  drain       a weapon's hits drain HP (byte 0 bit 0)
  st:S        a weapon's hits may inflict S (byte 3; S as strategy.py: poison, stone, paralysis, sleep,
              confusion, gradual-stone)
  cast:N      used as an item in battle it casts spell N (weapons: byte 4; items: 2E/91A0)
  nocast      no spell when used (weapons: byte 4 = $7F / $FF)
  ammo        used up as it is fired or thrown (byte 5 bit 7)
  backrow     no back-row penalty (btlfight.s back_row: weapons $3F-$41, the harps' class $11)
  res:E       armour: element E resisted (byte 0)
  weak:E      armour: the wearer weak to E (btleq.s: the resisted elements' neighbours, FF3's rule)
  imm:S       armour: immune to S (byte 3: death, stone, toad, silence, mini, blind, poison)
  immall      armour: immune to all seven
  noimm       armour: no immunities
  bonus       stat bonuses (byte 6, bits 7-3); nobonus: none
  noone       no job may equip it
  onejob      exactly one job may equip it
  heal:N      the field power of a Potion (item.s it_effect: 30, 120)
  bscript     a key item with a script for FF3's item select (B facing someone: 2C/8800 / 2C/8830, an npc
              other than 1); nobscript: none in either world
"""

ENTRIES = [
    # ---- claws (Karateka)
    (0x01, "Steel knuckles with a vicious bite. A plain, honest weapon for fists that already know their business.",
     "noel; nocast"),
    (0x02, "Curved claws in the shape of a cat's. Quick, sharp, and better than anything a Karateka can buy before "
           "them.", "noel; nocast"),
    (0x03, "Claws carved from a wyvern's talons. Their strikes carry fire and lightning, and used in battle they "
           "call {Aero} down on a foe.", "el:fire; el:lightning; cast:Aero"),
    (0x04, "Light claws said to be loved by fairies. Use them in battle and the fairies' mischief leaves a foe "
           "{Confuse}d.", "noel; cast:Confuse"),
    (0x05, "Claws forged in the underworld. Each blow can leave a foe poisoned, slowly sapping its strength.",
     "st:poison; nocast"),
    # ---- monk weapons
    (0x06, "Two rods joined by a short chain. Simple to make and swift to swing, though its blows are light.",
     "noel; nocast"),
    (0x07, "A sturdy wooden baton with a side handle, made for blocking and striking in one smooth motion.",
     "noel; nocast"),
    (0x08, "Three staves bound by chains. Harder to master than it looks, and harder still to dodge.",
     "noel; nocast"),
    # ---- rods
    (0x09, "A light rod of mythril, made for spellcasters. Its blows are feeble; its owners rarely mind.",
     "noel; nocast"),
    (0x0A, "A rod with a flame sealed in its head. Its blows carry fire.", "el:fire; nocast"),
    (0x0B, "A rod that is always cold to the touch. Its blows carry ice.", "el:ice; nocast"),
    (0x0C, "A rod that crackles with stored lightning. Its blows carry that charge.", "el:lightning; nocast"),
    (0x0D, "A rod holding every element but darkness. Its blows may turn a foe slowly to stone.",
     "el:fire; el:ice; el:lightning; el:wind; el:earth; el:holy; st:gradual-stone"),
    # ---- staves
    (0x0E, "A plain wooden staff. Better than bare hands, and a comfort on long walks.", "noel; nocast"),
    (0x0F, "A staff with a burning red gem. Use it in battle and it casts {Fire}, and it never runs dry.",
     "cast:Fire"),
    (0x10, "A staff with a frosted blue gem. Use it in battle and it casts {Blizzard}, as often as you like.",
     "cast:Blizzard"),
    (0x11, "A staff with a glittering yellow gem. Use it in battle and it casts {Thunder}, again and again.",
     "cast:Thunder"),
    (0x12, "A staff of living stone. Its blows carry earth and may slowly petrify a foe; used in battle, it casts "
           "{Break}.", "el:earth; st:gradual-stone; cast:Break"),
    (0x13, "A staff carved with ancient runes. Use it in battle and it casts {Blizzaga}, a frozen gale far beyond "
           "a novice's reach.", "noel; cast:Blizzaga"),
    (0x14, "A staff passed down by village elders. It sharpens the mind and spirit, and used in battle it casts "
           "{Cure}.", "bonus; cast:Cure"),
    # ---- hammers and axes (Viking)
    (0x15, "A heavy smith's hammer. Its blows carry lightning.", "el:lightning; nocast"),
    (0x16, "The hammer of the thunder god. Its blows carry lightning, and used in battle it calls down "
           "{Thundara}.", "el:lightning; cast:Thundara"),
    (0x17, "A broad axe made for war. Its strikes carry lightning.", "el:lightning; nocast"),
    (0x18, "A great two-bladed axe. Its strikes carry lightning, and it hits a good deal harder than it looks.",
     "el:lightning; nocast"),
    (0x19, "A spiked iron ball on a handle. Its blows carry lightning.", "el:lightning; nocast"),
    # ---- spears (Dragon Knight)
    (0x1A, "A spear that hums with storm and wind. Its thrusts carry both, and used in battle it calls "
           "{Thundara}.", "el:lightning; el:wind; cast:Thundara"),
    (0x1B, "A spear as light as a breeze. Its thrusts carry the wind, and used in battle it casts {Aero}.",
     "el:wind; cast:Aero"),
    (0x1C, "A cursed spear that thirsts for blood. Its thrusts carry the wind and drain the life of the foe, "
           "feeding it to the wielder.", "el:wind; drain"),
    (0x1D, "A spear blessed by the light. Its thrusts carry holy power and the wind; the undead fear it above all.",
     "el:holy; el:wind"),
    # ---- knives
    (0x1E, "A simple blade. Not much, but it is a start.", "noel; nocast"),
    (0x1F, "A short double-edged blade, easy to hide and easy to use.", "noel; nocast"),
    (0x20, "A knife of mythril: light, keen, and it never rusts.", "noel; nocast"),
    (0x21, "A parrying dagger made for the off hand. A Thief can make a good deal of it.", "noel; nocast"),
    (0x22, "A dagger of the legendary metal. Each cut drains the life of the foe and feeds it to the wielder.",
     "drain"),
    (0x23, "A dagger that slices the very air. Its cuts carry the wind, and used in battle it casts {Aero}.",
     "el:wind; cast:Aero"),
    # ---- swords
    (0x24, "A straight, dependable sword. Every warrior's first good friend.", "noel; nocast"),
    (0x25, "A blade made to lay the dead to rest. Its strikes carry holy power.", "el:holy; nocast"),
    (0x26, "A jewelled sword that sparkles beautifully. It is truly lovely to look at. As a weapon, it is truly "
           "hopeless.", "noel; nocast"),
    (0x27, "A sword of mythril, lighter and keener than steel.", "noel; nocast"),
    (0x28, "A sword whose blade twists like a snake. Its strikes carry lightning.", "el:lightning; nocast"),
    (0x29, "A sword sheathed in frost. Its strikes carry ice, and used in battle it casts {Blizzard}.",
     "el:ice; cast:Blizzard"),
    (0x2A, "A magic sword of old legend, its blade still keen after untold ages.", "noel; nocast"),
    (0x2B, "A sword that burns with the salamander's flame. Its strikes carry fire, and used in battle it casts "
           "{Fire}.", "el:fire; cast:Fire"),
    (0x2C, "A sword fit for a king, plain of ornament but superbly made.", "noel; nocast"),
    (0x2D, "A pair of throwing axes on one haft. Hard to master, harder to stand in front of.", "noel; nocast"),
    (0x2E, "A blade from an age long past. Its strikes are weak and carry holy power, but they may leave a foe "
           "paralysed.",
     "el:holy; st:paralysis; nocast"),
    (0x30, "A cursed sword that drinks blood. Each strike drains the life of the foe and feeds it to the wielder.",
     "drain; nocast"),
    (0x31, "A sword made as much for guarding as for striking. Used in battle, it casts {Protes} on an ally.",
     "noel; cast:Protes"),
    (0x32, "The sea god's great hammer. Its blows carry the force of the wind.", "el:wind; nocast"),
    (0x35, "A massive blade of earth. Its strikes carry earth and may slowly turn a foe to stone.",
     "el:earth; st:gradual-stone; nocast"),
    (0x36, "The sacred sword of legend. Its blade grants strength to the one who holds it.", "bonus; nocast"),
    (0x38, "The fabled blade that ends all battles. It grants strength, speed and stamina to its bearer.",
     "bonus; nocast"),
    (0x39, "A sword only an Onion Knight can wield. Its plain looks hide power beyond any other blade in the world.",
     "onejob; bonus; nocast"),
    # ---- katanas (Magic Knight)
    (0x2F, "A katana with a cold, beautiful edge. Its hits rarely miss.", "nocast"),
    (0x33, "A famed katana from a master smith. Heavy, sure, and wickedly sharp.", "nocast"),
    (0x34, "A katana with a chrysanthemum on its blade, prized by sword collectors everywhere. Its hits rarely miss.",
     "nocast"),
    (0x37, "The finest katana ever forged. Swift in the hand, it also quickens its bearer's step.",
     "bonus; nocast"),
    # ---- books (Scholar)
    (0x3A, "A heavy tome on the nature of fire. Swung at a foe, its pages strike with flame.", "el:fire; nocast"),
    (0x3B, "A heavy tome on the nature of ice. Swung at a foe, its pages strike with frost.", "el:ice; nocast"),
    (0x3C, "The complete lexicon of fire, twice as thick as the book and twice as hot. Its pages strike with flame.",
     "el:fire; nocast"),
    (0x3D, "A heavy tome on the nature of lightning. Swung at a foe, its pages strike with a spark.",
     "el:lightning; nocast"),
    (0x3E, "The complete lexicon of lightning. Its pages strike with a crackle and a flash.",
     "el:lightning; nocast"),
    (0x42, "The complete lexicon of ice, chilling to read and colder still to be hit with. Its pages strike with "
           "frost.", "el:ice; nocast"),
    # ---- thrown
    (0x3F, "A curved blade that flies out and comes home again. It strikes just as hard from the back row.",
     "backrow; noel"),
    (0x40, "A great ring blade shaped like the full moon. It strikes just as hard from the back row.",
     "backrow; noel"),
    (0x41, "A Ninja's throwing star, and one of the hardest-hitting weapons there is. It strikes just as hard "
           "from the back row.", "backrow"),
    # ---- bells (Geomancer)
    (0x43, "A bell of finely cut glass with a crystal-clear ring.", "noel; nocast"),
    (0x44, "A bell that tolls with the voice of the earth. Its ring may leave a foe paralysed.",
     "st:paralysis; nocast"),
    (0x45, "A bell engraved with runes. Its ring rarely misses its mark.", "noel; nocast"),
    # ---- harps (Bard)
    (0x46, "A harp named for its maker. Its music strikes just as hard from the back row.", "backrow"),
    (0x47, "A harp whose melody lulls foes to sleep. Its music does little harm; its gift is the lullaby. It "
           "plays as well from the back row.", "backrow; st:sleep"),
    (0x48, "A harp strung with a lamia's hair. Its music does little harm, but it leaves a foe confused. It plays "
           "as well from the back row.", "backrow; st:confusion"),
    (0x49, "The harp of the trickster god. Its music strikes hard and true, even from the back row.", "backrow"),
    # ---- bows
    (0x4A, "A simple wooden bow. Equip arrows in the other hand to use it.", "nocast"),
    (0x4B, "A long bow with a stronger pull. Equip arrows in the other hand to use it.", "nocast"),
    (0x4C, "A Hunter's bow with a deadly pull. Equip arrows in the other hand to use it.", "nocast"),
    (0x4D, "A bow carved with runes. Equip arrows in the other hand to use it.", "nocast"),
    (0x4E, "The bow of a legendary archer. Equip arrows in the other hand to use it.", "nocast"),
    # ---- arrows
    (0x4F, "Plain wooden arrows. Fire them from a bow; each shot uses one up.", "ammo; noel"),
    (0x50, "Arrows blessed with holy power, much feared by the undead. Each shot uses one up.", "ammo; el:holy"),
    (0x51, "Arrows with iron heads. Each shot uses one up.", "ammo; noel"),
    (0x52, "Arrows that carry lightning. Each shot uses one up.", "ammo; el:lightning"),
    (0x53, "Arrows that carry fire. Each shot uses one up.", "ammo; el:fire"),
    (0x54, "Arrows that carry ice. Each shot uses one up.", "ammo; el:ice"),
    (0x55, "Arrows tipped with a Medusa's gaze. They carry earth and may turn a foe to stone outright. Each shot "
           "uses one up.", "ammo; el:earth; st:stone"),
    (0x56, "The arrows of a legendary archer. Each shot uses one up.", "ammo; noel"),
    # ---- shields
    (0x58, "A shield of tanned leather. Light and cheap, and a lot better than nothing.", "noimm; nobonus"),
    (0x59, "An Onion Knight's shield. It looks like nothing at all, yet it wards off every ailment.",
     "onejob; immall"),
    (0x5A, "A light shield of mythril.", "noimm; nobonus"),
    (0x5B, "A shield of everlasting ice. It shrugs off fire, but leaves its bearer open to ice.",
     "res:fire; weak:ice"),
    (0x5C, "A shield carried by heroes of old. It protects against being turned to stone.", "imm:stone"),
    (0x5D, "A shield with a demon's face. It wards off the Toad curse.", "imm:toad"),
    (0x5E, "A shield of diamond. It turns aside lightning and protects against the Toad curse.",
     "res:lightning; imm:toad"),
    (0x5F, "A legendary shield bearing a gorgon's head. It protects against stone and the Toad curse, and lends "
           "its bearer speed.", "imm:stone; imm:toad; bonus"),
    (0x60, "The shield of the Genji clan. It protects against stone, the Toad curse and poison, and lends both "
           "strength and speed.", "imm:stone; imm:toad; imm:poison; bonus"),
    (0x61, "A shield of crystal from the Light's own hoard. It protects against stone, toads and shrinking, and "
           "lends strength, speed and stamina.", "imm:stone; imm:toad; imm:mini; bonus"),
    # ---- helmets
    (0x62, "A simple leather cap. Nearly anyone can wear one.", "noimm"),
    (0x63, "An Onion Knight's helm. It wards off every ailment and turns aside fire, ice, wind and earth.",
     "onejob; immall; res:fire; res:ice; res:wind; res:earth"),
    (0x64, "A light helmet of mythril.", "noimm"),
    (0x65, "A helm made from a great tusked shell.", "noimm"),
    (0x66, "A helm of everlasting ice. It shrugs off fire, but leaves its wearer open to ice.",
     "res:fire; weak:ice"),
    (0x67, "A strip of cloth tied tight around the brow. Favoured by those who fight with their fists.", "noimm"),
    (0x68, "The cap of a learned scholar.", "noimm"),
    (0x69, "A Thief's dark hood. It makes its wearer stronger, too.", "bonus"),
    (0x6A, "A band worn by masters of the martial arts. It lends strength and stamina.", "bonus"),
    (0x6B, "A horned helm worn by Vikings.", "noimm"),
    (0x6C, "A helm in the shape of a dragon's head, worn by Dragon Knights.", "noimm"),
    (0x6D, "A hat with a fine feather. It lends speed to the one who wears it.", "bonus"),
    (0x6E, "A helm of diamond. It turns aside lightning and protects against the Toad curse.",
     "res:lightning; imm:toad"),
    (0x6F, "The helm of the Genji clan. It protects against stone, the Toad curse and poison.",
     "imm:stone; imm:toad; imm:poison"),
    (0x70, "A helm of crystal. It protects against stone, the Toad curse and shrinking.",
     "imm:stone; imm:toad; imm:mini"),
    (0x71, "A ribbon to tie back one's hair. Anyone may wear it, and it wards off every ailment and turns aside "
           "fire, ice, wind and earth.", "immall; res:fire; res:ice; res:wind; res:earth"),
    # ---- armour
    (0x72, "Everyday clothes. Comfortable, at least.", "noimm"),
    (0x73, "Armour of hardened leather. Nearly anyone can wear it.", "noimm"),
    (0x74, "An Onion Knight's armour. It wards off every ailment.", "onejob; immall"),
    (0x75, "Light armour of mythril.", "noimm"),
    (0x76, "Armour made from a great tusked shell.", "noimm"),
    (0x77, "Armour of everlasting ice. It shrugs off fire, but leaves its wearer open to ice.",
     "res:fire; weak:ice"),
    (0x78, "Armour that burns without being consumed. It shrugs off ice, but leaves its wearer open to fire.",
     "res:ice; weak:fire"),
    (0x79, "A uniform for training in the martial arts.", "noimm"),
    (0x7A, "A Thief's dark clothing. Hard to hit and quick on the feet: it makes its wearer faster.", "bonus"),
    (0x7B, "Robes woven with protective charms for spellcasters.", "noimm"),
    (0x7C, "Heavy mail worn by Vikings.", "noimm"),
    (0x7D, "The uniform of a black belt. It makes its wearer quicker.", "bonus"),
    (0x7E, "A knight's suit of armour. It protects against being turned to stone.", "imm:stone"),
    (0x7F, "Armour with dragon scales, worn by Dragon Knights.", "noimm"),
    (0x80, "A Bard's colourful garb, made for performing.", "noimm"),
    (0x81, "The robes of a learned scholar.", "noimm"),
    (0x82, "A robe woven with the power of the land, worn by Geomancers.", "noimm"),
    (0x83, "Mail with a demon's face. It wards off the Toad curse.", "imm:toad"),
    (0x84, "Mail of diamond. It turns aside lightning and protects against the Toad curse.",
     "res:lightning; imm:toad"),
    (0x85, "Mail with a mirror's shine. A strong suit of armour for knights and the like.", "noimm"),
    (0x86, "A pure white robe that strengthens the spirit of its wearer.", "bonus"),
    (0x87, "A black robe that sharpens the mind of its wearer.", "bonus"),
    (0x88, "The armour of the Genji clan. It protects against stone, the Toad curse and poison.",
     "imm:stone; imm:toad; imm:poison"),
    (0x89, "Armour of crystal. It protects against stone, the Toad curse and shrinking.",
     "imm:stone; imm:toad; imm:mini"),
    (0x8A, "Armour rusted through and through. No one in the party can wear it.", "noone"),
    # ---- arms
    (0x8B, "A bracelet of copper for spellcasters.", "noimm"),
    (0x8C, "An Onion Knight's gauntlets. They ward off every ailment and lend strength, speed and stamina.",
     "onejob; immall; bonus"),
    (0x8D, "Gauntlets of mythril.", "noimm"),
    (0x8E, "A bracelet of mythril for spellcasters.", "noimm"),
    (0x8F, "A Thief's light gloves. They make their wearer stronger.", "bonus"),
    (0x90, "Heavy gauntlets of iron.", "noimm"),
    (0x91, "A wristband that lends strength to the arm that wears it.", "bonus"),
    (0x92, "A bracelet engraved with runes.", "noimm"),
    (0x93, "A bracelet of diamond. It turns aside lightning and protects against the Toad curse.",
     "res:lightning; imm:toad"),
    (0x94, "Gauntlets of diamond. They turn aside lightning and protect against the Toad curse.",
     "res:lightning; imm:toad"),
    (0x95, "A ring with a protective charm. Nearly anyone may wear it, and it lends stamina.", "bonus"),
    (0x96, "The gauntlets of the Genji clan. They protect against stone, the Toad curse and poison.",
     "imm:stone; imm:toad; imm:poison"),
    (0x97, "Gauntlets of crystal. They protect against stone, the Toad curse and shrinking.",
     "imm:stone; imm:toad; imm:mini"),
    # ---- key items
    (0x98, "A key that opens locked doors. Stand facing one and press B, then choose the key.", "bscript"),
    (0x99, "A favourite treat of chocobos. Some say a very large chocobo will come out for one.", "bscript"),
    (0x9A, "A horn of the dwarves, precious to them beyond words.", "bscript"),
    (0x9B, "A great jewel, the lost eye of a dragon statue.", "bscript"),
    (0x9C, "A cog from some great mechanism. Hold on to it.", "bscript"),
    (0x9D, "A key said to open the way into Eureka.", "bscript"),
    (0x9E, "A fang filled with the power of wind. One of four.", "nobscript"),
    (0x9F, "A fang filled with the power of fire. One of four.", "nobscript"),
    (0xA0, "A fang filled with the power of water. One of four.", "nobscript"),
    (0xA1, "A fang filled with the power of earth. One of four.", "nobscript"),
    (0xA2, "The lute of the great sage Noah, handed down through the ages.", "bscript"),
    (0xA3, "A key to the Syrcus Tower.", "bscript"),
    (0xA4, "Bread baked by the little people. Eaten on a world map, it shows the lie of the whole land. One bite "
           "and it is gone.", "nobscript"),
    # ---- usable items
    (0xA6, "A trusty remedy brewed from herbs. Restores some HP to one ally.", "heal:30"),
    (0xA7, "A potion of far greater strength. Restores a great deal of HP to one ally.", "heal:120"),
    (0xA8, "A legendary cure-all. Fully restores the HP and MP of one ally.", ""),
    (0xA9, "A feather from the legendary phoenix. Revives a fallen ally with a sliver of HP. Undead foes find it "
           "fatal.", "cast:Raise"),
    (0xAA, "A golden needle with mystic power. Cures Stone, and in battle it halts a petrification still under "
           "way.", "cast:Stona"),
    (0xAB, "A kiss that lifts the Toad curse.", ""),
    (0xAC, "An herb that soothes the throat. Cures Silence, so spells can be cast again.", ""),
    (0xAD, "A magic mallet. Outside battle, a tap shrinks an ally or brings a shrunken one back to size; in battle "
           "it only lifts Mini.", ""),
    (0xAE, "Soothing drops for the eyes. Cures Blind.", "cast:Blindna"),
    (0xAF, "An herbal medicine that cures Poison.", "cast:Poisona"),
    (0xB0, "A charm with an otter's head. Use it inside a dungeon or town to warp to the outside, though some "
           "places will not allow it. In battle, it casts {Teleport}.", "cast:Teleport"),
    # ---- battle items
    (0xB1, "A shard of a Bomb that still burns. In battle, it casts {Fira}.", "cast:Fira"),
    (0xB2, "A bottled wind from the frozen south. In battle, it casts {Blizzara}.", "cast:Blizzara"),
    (0xB3, "A spark of the thunder god's anger. In battle, it casts {Thundara}.", "cast:Thundara"),
    (0xB4, "The arm of a Bomb, still smouldering with fury. In battle, it casts {Firaga}.", "cast:Firaga"),
    (0xB5, "A bottled wind from the frozen north. In battle, it casts {Blizzaga}.", "cast:Blizzaga"),
    (0xB6, "The full fury of the gods. In battle, it casts {Thundaga}.", "cast:Thundaga"),
    (0xB7, "A drum that rumbles like the earth itself. In battle, it casts {Quake}.", "cast:Quake"),
    (0xB8, "A scale from a lamia. In battle, it casts {Confuse}.", "cast:Confuse"),
    (0xB9, "A strong wine from the god of revelry. In battle, it casts {Haste}.", "cast:Haste"),
    (0xBA, "A hard turtle shell. In battle, it casts {Protes}.", "cast:Protes"),
    (0xBB, "A devil's deadly sigh. In battle, it casts {Kill}.", "cast:Kill"),
    (0xBC, "A pocket of endless darkness. In battle, it casts {Teleport}.", "cast:Teleport"),
    (0xBD, "A scent that smells of the grave. In battle, it casts {Death}.", "cast:Death"),
    (0xBE, "A kiss from the queen of the night. In battle, it casts {Drain}.", "cast:Drain"),
    (0xBF, "A tengu's yawn, strong enough to blow down a forest. In battle, it casts {Aeroga}.", "cast:Aeroga"),
    (0xC0, "A tool for cracking hard shells. In battle, it casts {Erase}.", "cast:Erase"),
    (0xC1, "A needle that numbs. In battle, it casts {Shade}.", "cast:Shade"),
    (0xC2, "A charm that steals the voice. In battle, it casts {Silence}.", "cast:Silence"),
    (0xC3, "A soft pillow stuffed with wool. In battle, it casts {Sleep}.", "cast:Sleep"),
    (0xC4, "The head of a Bomb, ready to burst. In battle, it casts {Flare}.", "cast:Flare"),
    (0xC5, "A shimmering curtain of light. In battle, it casts {Reflect}.", "cast:Reflect"),
    (0xC6, "A chocobo at the end of its patience. In battle, it casts {Flare}.", "cast:Flare"),
    (0xC7, "A scent of pure white blossoms. In battle, it casts {Holy}.", "cast:Holy"),
]
