"""Item descriptions (owner, 2026-12-03: "Pressing Select on an item (even in shops!) should show text that
describes what that item does ... 1: accurate 2: not too terse, with some personality similar to the official
writing already in place; use that voice 3: explains the technical without getting too technical that the player
cannot make discoveries").

Our own text (FF1 has none): written from what each item does in this build, read from the user's ROM data
(weapon / armour stats, elements, enemy categories, the spells they cast, who may use them) and the native
engine's item routines. No numbers: strong / light / accurate, what it resists, what it is good against, what
it does when raised in battle (Items) or used from the menu. The voice follows the translation's own item and
menu lines ("What a whopper of a ruby!!", "Turning to stone is, frankly, a burden on everyone.").

SELECT on an item shows it (src/idesc.s): the Items screen, the Equip screen (slots and lists), Packs, and
the shops' buy and sell lists. Shown under the item's name, at most 6 lines of 18 columns (wrapped here).

Bank IDESC_BANK: at $4000 a table of 3 bytes per name index (0-255, then 256 + k for Dawn of Souls'
consumables): bank, address (bank 0: none); the texts ($0A between lines, 0 at the end) after it, spilling
into IDESC_BANK2."""
import text

IDESC_BANK, IDESC_BANK2 = 82, 83
N_INDEX = 256 + 40
LINES, COLS = 6, 18

DESC = {
    # ---- key items (names as the translation has them)
    'Lute': "An old lute, its strings still sweet. The tale goes that its song once moved the very stones.",
    'Crown': "A crown bearing a mystical color. Its rightful owner surely misses it terribly. Or says so, anyway.",
    'Crystal Eye': "A crystal ball so clear you can almost see through it. Someone who cannot see would treasure it.",
    'Waking Medicine': "Bitter enough to wake the dead. Well, not the dead. But a very deep sleeper, certainly!",
    'Mystic Key': "A key that undoes seals. Doors that sneered at you before will swing right open now.",
    'Nitro Powder': "Volatile powder that could blow a hole clean through a mountain. Handle it gently!",
    'Adamantite': "A legendary metal, harder than anything else. Only a true master smith could ever work it.",
    'Rosetta Stone': "A stone slab covered in strange letters. A learned scholar might make sense of it.",
    'Star Ruby': "What a whopper of a ruby!! Something with a big appetite for gems would find it delicious.",
    'Staff of Earth': "A staff in which the spirits of earth and greenery dwell. Even solid rock heeds it.",
    'Floating Stone': "A mysterious stone that tugs gently upward, as if it longs for the sky.",
    'Chime': "A chime handed down among the Sky People. Its clear tone opens the way into their tower.",
    "Rat's Tail": "Doesn't this kinda stink?! A proud dragon king asks for one to prove a hero's courage.",
    'Warp Cube': "Colors swirl inside the cube. It can carry you to a place no stairs or ship can reach.",
    'Fairy Bottle': "A bottle with something small and glowing inside, tapping on the glass to be let out.",
    'Water of Air': "Water that bubbles with air. With it, the party can breathe beneath the sea.",
    'Canoe': "A light little canoe. With it the party can paddle along rivers. Wonderful!",
    # ---- consumables
    'Sleeping Bag': "A cozy bag for a nap on the world map. Everyone gets a little HP back, and may save.",
    'Tent': "A roomy tent for the world map. Everyone recovers a fair bit of HP, and may save.",
    'Cottage': "A whole cottage for the world map! HP restored for all; save, and magic comes back too.",
    'Potion': "Medicine that restores some HP to one ally. Drink it in battle with Medicine, too.",
    'Antidote': "Being poisoned is so uncool! Cures one ally's poison, in battle or out of it.",
    'Golden Needle': "Turned to stone? A prick of this needle sets one ally right. Only outside battle.",
    'Hi-Potion': "A stronger brew than a Potion. Restores plenty of HP to one ally, in battle or out.",
    'X-Potion': "Restores every last drop of one ally's HP. In battle it shakes off ailments too.",
    'Ether': "Restores one charge of magic on each spell level for one ally.",
    'Turbo Ether': "A double-strength Ether: two charges back on each spell level for one ally.",
    'Dry Ether': "Fills one ally's magic all the way back up, on every spell level.",
    'Elixir': "The real thing! One ally's HP and magic restored completely.",
    'Megalixir': "An Elixir for everyone at once: the whole party's HP and magic restored completely.",
    'Phoenix Down': "A feather warm with life. Brings a fallen ally back on their feet, even mid-battle. Barely, mind you.",
    'Remedy': "In battle it cures nearly any ailment but stone. Outside battle it only bothers with poison.",
    'Eye Drops': "Clears the eyes of one blinded ally. Only in battle.",
    'Echo Grass': "A grass that coaxes the voice back. Cures one ally's silence in battle.",
    'Emergency Exit': "Lost... can't get out...? Whisks the party out of a dungeon to the world map.",
    "Spider's Silk": "Sticky silk to throw in battle. It tangles all foes, so they attack less often.",
    'White Fang': "A fang cold as a glacier. Throw it in battle and ice crashes down on all foes.",
    'Red Fang': "A fang hot as a forge. Throw it in battle and fire engulfs every foe.",
    'Blue Fang': "A fang crackling with energy. Throw it in battle and lightning strikes all foes.",
    'Light Curtain': "A shimmering veil. In battle it shields one ally from every kind of element.",
    'Red Curtain': "A veil red as embers. In battle the whole party shrugs off fire much better.",
    'White Curtain': "A veil white as snow. In battle the whole party shrugs off cold much better.",
    'Blue Curtain': "A veil that hums with static. In battle the party shrugs off lightning much better.",
    'Lunar Curtain': "A veil of moonlight. In battle one ally becomes far harder to hit.",
    "Hermes' Shoes": "Winged shoes! In battle, one ally strikes twice as many times as before.",
    'Vampire Fang': "A fang that numbs what it bites. In battle it can paralyze a foe.",
    'Cockatrice Claw': "A claw with a stony curse. In battle it can turn a foe to stone for good.",
    "Giant's Tonic": "A tonic for the bold. In battle its drinker's attacks grow much fiercer.",
    'Faerie Tonic': "A sweet faerie brew. In battle it toughens up the whole party's defense.",
    'Strength Tonic': "A tonic that bulges the muscles. In battle one ally's attack goes up.",
    'Protect Drink': "A drink that hardens the skin. In battle one ally's defense goes up.",
    'Speed Drink': "A drink that makes the heart race. In battle one ally strikes twice as often.",
    'Golden Apple': "A shining apple. Whoever eats it gains a good boost to maximum HP, for good.",
    'Silver Apple': "A gleaming apple. Whoever eats it gains a little more maximum HP, for good.",
    'Soma Drop': "A drop of divine nectar. Whoever drinks it can cast one more spell on each level they know.",
    'Power Plus': "Makes its user a little stronger. For good!",
    'Stamina Plus': "Makes its user a little hardier. Vitality goes up, for good!",
    'Mind Plus': "Makes its user a little cleverer. Intelligence goes up, for good!",
    'Speed Plus': "Makes its user a little nimbler. Agility goes up, for good!",
    'Luck Plus': "Makes its user a little luckier. Who doesn't want that? For good!",
    # ---- weapons
    'Nunchaku': "Two sticks and a chain. Monks and Ninjas can make them whirl with frightening speed.",
    'Knife': "A plain little knife. Not exactly fearsome, but light, quick and easy to land a hit with.",
    'Staff': "A sturdy walking stick. Nearly anyone can swing it, which is about the nicest thing to say.",
    'Rapier': "A slender blade for the nimble. Its point slips through gaps in armor now and then.",
    'Hammer': "A simple iron hammer. White Magicians are allowed to bonk things with it, and they do!",
    'Broad Sword': "A broad, honest blade. Many a Warrior's first real friend, and a fine one at that.",
    'Battle Axe': "A heavy axe that hits hard, when it hits. Only the strong-armed need apply.",
    'Scimitar': "A curved blade from the desert. Light enough for a Thief to wield with style.",
    'Iron Nunchaku': "Nunchaku with iron where the wood used to be. Monks call that progress. Foes do not.",
    'Dagger': "A keen dagger, a step up from a kitchen knife. Quick in the hand and easy to land.",
    'Ringed Staff': "A staff hung with jangling iron rings. Far too heavy for any magician to carry.",
    'Saber': "A well-balanced saber. Its point finds a foe's weak spots more often than most.",
    'Longsword': "A long, reliable blade, the pride of many a town smithy.",
    'Great Axe': "A huge double-bladed axe. Swing it and hope! When it connects, foes notice.",
    'Falchion': "A broad curved blade. Thieves can carry it too, and look terribly dashing doing it.",
    'Mythril Knife': "A knife of shining mythril. Light as a feather and remarkably accurate.",
    'Mythril Sword': "A blade of mythril, light and true. Plenty of heroes carry one a long, long way.",
    'Mythril Hammer': "A mythril hammer, light enough for gentle hands. White Magicians love it.",
    'Mythril Axe': "A mythril axe with a wicked edge. Lighter than iron and a whole lot nastier.",
    'Flame Sword': "A flaming blade. Foes that fear fire, the undead and beasts that mend their own wounds all suffer.",
    'Icebrand': "A sword cold enough to frost your breath. It strikes true, and foes weak to ice feel it deeply.",
    'Wyrmkiller': "Forged to hunt dragons. Against scaly beasts it strikes surer and harder.",
    'Great Sword': "An enormous blade for felling giants. The bigger they are, the more it likes them.",
    'Sun Blade': "A blade that holds the light of dawn. The undead find it simply unbearable.",
    'Coral Sword': "A sword of sea coral. Creatures of the deep are strangely helpless against it.",
    'Werebuster': "A blade meant for werebeasts. Anything that changes shape by moonlight dreads it.",
    'Rune Blade': "A blade etched with runes that unravel spellcraft. Mages and their kind fall before it.",
    'Staff of Power': "A staff humming with raw strength. Even a magician can really hit something with it.",
    'Light Axe': "A holy axe, deadly to the undead. Raise it in battle and its light sears every undead foe.",
    'Staff of Healing': "A staff that hums a soothing tune. Raise it in battle and the whole party heals.",
    'Staff of Sorcery': "A staff with a temper. Raise it in battle and fire rolls over every foe.",
    'Defender': "A knight's sword, well balanced and sure. Raise it in battle and its bearer grows hard to hit.",
    "Wizard's Staff": "A staff for Black Wizards alone. Wave it in battle and foes forget who their friends are.",
    'Sharp Sword': "Honed to a frightening edge. It finds weak spots far more often than common blades.",
    'Cat Claw': "Claws on a glove, swift and sure. Even a Black Wizard can scratch with these!",
    'Thor Hammer': "Thunder sleeps in this hammer. Raise it in battle and lightning crashes on every foe.",
    'Raise Saber': "A blade steeped in a choking curse. Raise it in battle and a deadly cloud rolls over the foes.",
    "Sasuke's Katana": "A legendary katana only a Ninja can master. Swift, sure and wickedly sharp.",
    'Excalibur': "The sword of legend, for Knights alone. Whatever a foe fears, this blade has a bit of it.",
    'Masamune': "The finest blade ever forged, and it will let anyone hold it. Truly the last word in swords.",
    # ---- armour
    'Clothes': "Plain clothes. Better than nothing, but only just. Anyone can wear them.",
    'Leather Armor': "Tough leather armor. Light, cheap and better than wishing.",
    'Chain Mail': "Linked iron rings. Solid protection, though it slows a dodge a little.",
    'Iron Armor': "Heavy iron plate. It stops a lot of blows, and you will not be dodging many.",
    "Knight's Armor": "Full plate for Warriors and Knights. Wonderfully sturdy, terribly heavy.",
    'Mythril Mail': "Mail of mythril: good protection that hardly weighs a thing.",
    'Flame Mail': "Armor that smolders with inner fire. Cold attacks barely bother its wearer.",
    'Ice Armor': "Armor of never-melting ice. Fire attacks barely bother its wearer.",
    'Diamond Armor': "Glittering diamond plate for Knights. Superb protection, and lightning glances off it.",
    'Dragon Mail': "Made from dragon scales, for Knights. Fire, cold and lightning all lose their bite.",
    'Copper Bracelet': "A copper charm worn in place of armor. Light as air, though it does not guard much.",
    'Silver Bracelet': "A silver charm worn in place of armor. Light as air, and decent protection.",
    'Ruby Bracelet': "A ruby charm worn in place of armor. Light as air, and good protection.",
    'Diamond Bracelet': "A diamond charm worn in place of armor. Light as air, and splendid protection.",
    'White Robe': "A robe for White Wizards. It guards against fire and death. Raise it in battle to hide the party.",
    'Black Robe': "A robe for Black Wizards. It guards against cold and time. Raise it in battle to call a blizzard.",
    'Leather Shield': "A leather shield. A little extra between you and the teeth.",
    'Iron Shield': "A sturdy iron shield. Warriors swear by it.",
    'Mythril Shield': "A light, strong mythril shield. A real step up!",
    'Flame Shield': "A shield warm to the touch. Cold attacks barely bother whoever holds it.",
    'Ice Shield': "A shield cold to the touch. Fire attacks barely bother whoever holds it.",
    'Diamond Shield': "A brilliant shield for Knights. Lightning glances right off it.",
    'Aegis Shield': "A holy shield for Knights. It wards off poison and petrifying gazes alike.",
    'Buckler': "A small round shield. Thieves and Red Magicians can carry it too.",
    'Protect Cape': "A cape woven with protective charms. Even magicians may wear it.",
    'Leather Cap': "A leather cap. Keeps the rain off, and the occasional rock.",
    'Helmet': "An iron helmet. Simple and sensible.",
    'Great Helm': "A heavy helm that covers the whole head. Sturdy, if a little hard to see out of.",
    'Mythril Helm': "A light, strong helm of mythril.",
    'Diamond Helm': "A glittering helm for Knights. Excellent protection.",
    'Helm of Healing': "A helm with a gentle glow. Raise it in battle and the whole party heals.",
    'Ribbon': "Just a ribbon? It guards its wearer against every element and nearly every ailment!",
    'Leather Gloves': "Leather gloves. Anyone can wear them, and they help a little.",
    'Bronze Gauntlets': "Bronze gauntlets. A bit of extra armor for the hands.",
    'Steel Gauntlets': "Steel gauntlets. Solid, but heavy on the wrists.",
    'Mythril Gauntlets': "Mythril gauntlets, light and strong. Red Wizards can wear them too.",
    'Gauntlet': "A gauntlet crackling with power. Raise it in battle and lightning strikes all foes.",
    "Giant's Gauntlets": "Gauntlets with the strength of giants. Raise them in battle to make your blows fiercer.",
    'Diamond Gauntlets': "Diamond gauntlets for Knights. The best protection hands can get.",
    'Protect Ring': "A ring with a quiet charm. Anyone may wear it, and it wards off death magic.",
    # ---- the Bestiary's reward
    "Collector's Ring": "A ring for one who has met every monster. It wards off poison and stone. Anyone may wear it.",
    # ---- Dawn of Souls' weapons
    'Ultima Weapon': "A blade of light from the deepest shrines. Its power is like nothing else in this world.",
    'Ragnarok': "A sword of world-ending fury for Knights. Raise it in battle and a terrible blast hits all foes.",
    'Murasame': "A katana for Ninjas that finds weak spots with ease. Raise it in battle to guard an ally.",
    'Lightbringer': "A sword of dazzling light for Red Wizards. Raise it in battle and holy light falls on all foes.",
    'Rune Staff': "A White Wizard's staff of runes. Raise it in battle to heal the whole party generously.",
    'Judgment Staff': "A Black Wizard's staff of doom. Raise it in battle to call a ruinous blast on all foes.",
    'Dark Claymore': "A huge dark blade. Hard to aim, but when it lands, it lands like a falling tower.",
    'Duel Rapier': "A dueling blade, quick and precise. It rarely misses its mark.",
    'Braveheart': "A sword that almost never misses. Raise it in battle to fill the foes' heads with confusion.",
    'Deathbringer': "An ominous blade for Red Wizards. Raise it in battle and death comes for a single foe.",
    'Enhancer': "A finely made sword that suits Warriors and Red Magicians alike.",
    'Gigantaxe': "A titanic axe. Wild, inaccurate and utterly devastating when it lands.",
    'Viking Axe': "A seafarer's axe, well balanced and dependable.",
    'Rune Axe': "An axe of runes that cuts deep. Raise it in battle to mend one ally's wounds a great deal.",
    'Ogrekiller': "An axe made for ogres and giants. Against the big ones it bites harder.",
    'Kikuichimonji': "A famed katana with a chrysanthemum crest. Sharp, light and very sure.",
    'Asura': "A katana named for a god of war. Steady and reliable in skilled hands.",
    'Kotetsu': "A sturdy katana. Not the most famous blade, but an honest one.",
    'War Hammer': "A massive hammer. White Wizards may swing it, and they swing it hard.",
    'Assassin Dagger': "A dagger for dark work, and very accurate. Raise it in battle to fell a weaker foe at once.",
    'Orichalcum': "A dagger of fabled orichalcum. Light, keen and unerring.",
    'Mage Masher': "A dagger that hates magic. Raise it in battle to silence the foes' spells.",
    'Gladius': "A short soldier's blade, quick and sure. Even a Black Magician can hold their own with it.",
    "Sage's Staff": "A sage's staff, light enough for any magician. It hums faintly with old wisdom.",
    # ---- Dawn of Souls' armour
    'Crystal Mail': "Armor of living crystal for Knights and Ninjas. Superb, and it wards off poison and stone.",
    "Thief's Armlet": "An armlet favored by thieves. Light as air and surprisingly protective.",
    'Black Garb': "Dark garb for Thieves and Ninjas. Light, silent and very protective.",
    'Kenpogi': "A martial artist's training gi. Monks fight best unburdened, after all.",
    'Power Vest': "A vest that tightens the muscles. Splendid protection for Monks.",
    'Red Jacket': "A dashing red jacket. It shrugs off fire, and looks good doing it.",
    "Sage's Surplice": "A surplice of wise sages. Any magician may wear it.",
    'Light Robe': "A robe woven from light, for White Magicians and Wizards. Excellent protection.",
    'Gaia Gear': "A robe of the earth's power, for Black Magicians and Wizards. It wards off quakes, poison and stone.",
    "Bard's Tunic": "A traveling bard's tunic. Anyone can wear it, and it holds up well.",
    'Genji Armor': "Armor of the legendary Genji. It wards off poison, stone and death.",
    'Genji Shield': "A Genji shield. It wards off poison and stone, though it is rather heavy.",
    'Crystal Shield': "A shield of living crystal. It wards off poison and stone.",
    "Hero's Shield": "The shield of a true hero. It guards against every element and nearly every ailment!",
    'Zephyr Cape': "A cape light as a breeze. Even magicians can wear it.",
    'Elven Cloak': "A cloak woven by elves. Light, and better protection than it looks.",
    'Genji Helm': "A Genji helm. It wards off poison and stone.",
    'Crystal Helm': "A helm of living crystal. It wards off poison and stone.",
    'Black Cowl': "A dark hood for Thieves and Ninjas. Good protection for something so light.",
    'Twist Headband': "A twisted cloth headband. It keeps the sweat out of a fighter's eyes.",
    'Tiger Mask': "A fierce tiger mask. Foes may laugh, but it protects well.",
    'Feathered Cap': "A jaunty cap with a feather. Light and cheerful.",
    'Red Cap': "A red cap for Red Magicians and Wizards. Good protection, and dashing too.",
    "Wizard's Hat": "A pointed hat for magicians. Every wizard needs one.",
    "Sage's Mitre": "A tall mitre for White and Black magic users.",
    'Crystal Gloves': "Gloves of living crystal. They ward off poison and stone.",
    "Thief's Gloves": "Nimble gloves for Thieves and Ninjas.",
    'Crystal Ring': "A crystal ring that wards off ailments that cloud the mind and body.",
    "Angel's Ring": "A ring blessed by angels, for magic users.",
    'Genji Gloves': "Genji gauntlets. They ward off poison and stone.",
}


def wrap(s, width=COLS):
    """greedy word wrap"""
    out, cur = [], ''
    for w in s.split():
        if not cur: cur = w
        elif len(cur) + 1 + len(w) <= width: cur += ' ' + w
        else: out.append(cur); cur = w
    if cur: out.append(cur)
    return out


def banks(names_of):
    """names_of: {name index: item name} for every item that can be listed (build.py); -> the two banks"""
    b1 = bytearray(3 * N_INDEX); b2 = bytearray()
    missing = []
    for idx in sorted(names_of):
        name = names_of[idx]
        if name not in DESC:
            missing.append(name); continue
        lines = wrap(DESC[name])
        assert len(lines) <= LINES and all(len(l) <= COLS for l in lines), (name, lines)
        blob = bytes(0x0A if ch == '\n' else text.code_of(ch) for ch in '\n'.join(lines)) + b'\0'
        if len(b1) + len(blob) <= 0x4000:
            bk, a = IDESC_BANK, 0x4000 + len(b1); b1 += blob
        else:
            bk, a = IDESC_BANK2, 0x4000 + len(b2); b2 += blob
        b1[3 * idx:3 * idx + 3] = bytes([bk, a & 0xFF, a >> 8])
    assert not missing, 'no description: %s' % missing
    assert len(b2) <= 0x4000
    return bytes(b1).ljust(0x4000, b'\xff'), bytes(b2).ljust(0x4000, b'\xff')
