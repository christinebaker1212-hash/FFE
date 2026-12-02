"""The FF1 Bestiary's Strategy pages (owner, 2026-12-02): a fight strategy for each of FF1's 128 monsters as this
game plays them. They began as translations of the 攻略法 notes of "ファイナルファンタジー1 完全攻略"
(cour89.com/ff1/monsters/ and /ff1/bosses/, a guide to the PSP / mobile releases; the author's permission and the
credit are in docs/credits.md, not in the game), then were set to the user's ROM: every weakness, resistance,
category, ailment, spell, skill, hit count and number named here is checked against the ROM at build time
(strategy.py), and nothing only another release has is left (its items and drops, its Defend command, its HP,
places and formations the ROM cannot confirm). The game's own names throughout (script/ff1).

{Name} is an item, weapon, armour or spell of the game, drawn with its icon; the build refuses one it cannot find.

Claims (checked against the ROM by strategy.py):
  weak:E / resist:E   element E (status stone time death fire ice bolt earth) in the monster's weak / resisted
                      elements;  noweak  no weakness at all
  cat:C               its category bits include C (dragon giant undead were water mage regen)
  st:A / nost         its attack inflicts ailment A (death stone poison blind numb sleep mute confuse) / none
  casts:X / nocast    X is one of its spells or skills (a skill also as Name(ailment) / Name(damage)) / none
  good:W              weapon W carries an element it is weak to or a category it has
  noresist:E          it does not resist element E;  uses:I=S  item I casts spell S when used
  hp / hits / exp / gil / dmg / df / ev / acc / mdef  with = < > N: its numbers

ENTRIES: (the site's page number, FF1 monster id, text, claims)."""

ENTRIES = [
    (1, 0, 'The weakest monster there is: 8 HP and nothing but Fight. Even a White Magician at level 1 can fell one '
           'with a blow or two of a {Hammer}, so it is safe experience and gil for anyone.',
     'hp=8; nocast; nost'),
    (2, 1, 'A Goblin in other colours, met early. It has twice a Goblin\'s HP and better numbers all round, but it is '
           'no real trouble even at level 1. With 18 gil each, it is a quick way to raise money for your first spells.',
     'hp=16; gil=18; nocast; nost'),
    (3, 2, 'A fierce wolf. Its attack matches the Goblin Guard\'s and it has no defense, but it dodges well, so your '
           'blows can miss. For a sure kill, use {Fire} or {Thunder}.',
     'dmg=8; df=0; ev>30; nocast'),
    (8, 3, 'Often leads a pack of Wolves. With 72 HP and no weakness it takes a while to bring down, so defeat the '
           'Wolves first, then strike it together.',
     'hp=72; noweak; nocast'),
    (9, 4, 'A poison-green wolf, usually in packs; its attacks poison. Bring {Poisona} or {Antidote}s where it roams. '
           'It is a were-beast, so the {Werebuster} strikes it hard. It also regains HP each round.',
     'st:poison; good:Werebuster; cat:regen'),
    (69, 5, 'Comes in packs and breathes Snowstorm one after another. One Snowstorm does little, but several in a row '
            'add up. Its HP is low and fire is its weakness: {Fira} clears the pack.',
     'casts:Snowstorm(damage); weak:fire; hp<100'),
    (16, 6, 'High HP and attack for the early part of the journey, a little short of an Ogre\'s. Focus on one at a '
            'time. By the time you explore the Earth Cave or Gurgu Volcano it is no trouble at all.',
     'hp=92; nocast; nost'),
    (64, 7, 'A lizard that breathes Flame on the whole party. Its HP is high but its attack is modest, and Flame is '
            'no threat while your HP is high. You need no {Blizzara}: ice is its weakness, and the {Icebrand} cuts '
            'it down easily. It gives a lot of experience.',
     'casts:Flame(damage); hp>250; weak:ice; good:Icebrand; exp>2000'),
    (82, 8, 'Its Glare can turn a member to stone. It has no weakness, but its HP is modest: defeat them one by one. '
            'If someone is stoned, cure them at once with a {Golden Needle} or {Stona}.',
     'casts:Glare(stone); noweak; hp<200'),
    (40, 9, 'A brawny monster met in many places from the middle of the journey. Its attack is high: in the Earth '
            'Cave a Black Magician with low HP is in danger. Keep the frail members\' HP topped up and leave the '
            'fighting to your strongest.',
     'dmg=38; nocast'),
    (71, 10, 'A Gigas of ice, with high HP and attack; it only fights. Keep everyone\'s HP high so no one falls to one '
             'blow, and strike its fire weakness with the {Flame Sword} or {Fira}.',
     'weak:fire; good:Flame Sword; nocast; hp>300'),
    (65, 11, 'One of Gurgu Volcano\'s toughest common monsters, with a heavy attack; it only fights. Keep your Black '
             'Magician\'s HP topped up and let a Warrior with the {Icebrand} strike its ice weakness.',
     'nocast; weak:ice; good:Icebrand; dmg>70'),
    (18, 12, 'A fish-man met on the water: low HP and low numbers all round, easy even right after you get the ship. '
             'It often comes in groups, so with MP to spare, {Thundara} clears them all.',
     'hp=28; weak:bolt; nocast'),
    (19, 13, 'Often leads a group of Sahagins. Its HP is a little higher, so defeat the Sahagins first and then strike '
             'it together, or clear them all at once with {Thundara}. It carries good experience and gil, so early '
             'on it is worth fighting rather than running.',
     'hp=64; weak:bolt; nocast'),
    (93, 14, 'A Sahagin prince that lives deep in the Undersea Shrine, among Sahagin Chiefs. If one {Thundara} does '
             'not finish the group, let your fighters finish the rest.',
     'weak:bolt; hp>200; nocast'),
    (17, 15, 'Bikke\'s pirates must be beaten to get the ship. Nine attack at once, but each has far less HP than a '
             'Wolf: a party that can explore the Temple of Chaos should win. Rest at the inn first to be safe.\n'
             'Cast {Sleep} on the first turn to stop most of them, then defeat them one by one. With 6 HP each, one '
             'blow from anyone fells one, and {Fire} or {Thunder} never fails.',
     'hp=6; nocast'),
    (20, 16, 'A stronger kind of Pirate, better in every way, but no real trouble. Unlike the Sahagins and Sharks it '
             'is not weak to lightning; {Thundara} on all of them still finishes them quickly. Each carries plenty '
             'of gil.',
     'hp=50; noweak; gil=120; nocast'),
    (21, 17, 'A large man-eating shark with a lot of HP and a strong attack for the early part of the journey. Stay '
             'calm and it is no trouble: lightning is its weakness, and {Thunder} brings it down smoothly. Its '
             'experience is very high for this point, so count yourself lucky.',
     'hp=120; weak:bolt; exp>250; nocast'),
    (94, 18, 'Tough, with high HP, but it only fights: a Knight and your other fighters attacking together defeat it '
             'easily. There is no need to strike its lightning weakness with {Thundaga}.',
     'hp>300; weak:bolt; nocast'),
    (22, 19, 'A grotesque floating eye. Big as it looks, it has only 10 HP and little else. But its Glare paralyzes, '
             'and a paralyzed member leaves you struggling against the rest. Defeat it before anything else.',
     'hp=10; casts:Glare(numb)'),
    (95, 20, 'Tries to weaken the party, blinding with Flash and paralyzing with its Glare. Strike it together and '
             'defeat it before it does. It carries a great deal of experience and gil, so meeting it is good luck.',
     'casts:Flash(blind); casts:Glare(numb); exp>3000; gil>3000'),
    (5, 21, 'A skeleton with a sword. Its attack is fair, but its HP is very low, and one Fight usually defeats it. '
            '{Dia} from a White Magician clears them all, but if you want to save MP for healing, don\'t use it too '
            'often.',
     'hp=10; cat:undead; nocast'),
    (31, 22, 'Often found alone among a crowd of Skeletons. Its HP and defense are high, so Fight alone takes time. '
             'Hit it and the Skeletons together with {Fira} or {Adia}.',
     'hp>100; df>10; weak:fire; cat:undead'),
    (7, 23, 'Its HP and attack are high for the start of the journey, so don\'t take it lightly. Rather than wear it '
            'down, strike its fire weakness with {Fire} and finish it early.',
     'weak:fire; hp=56; nocast'),
    (28, 24, 'Despite its big mouth and sharp fangs, its attack is weak. But its blows paralyze, and often: with other '
             'monsters around, defeat it first. If two or more members are paralyzed, there is no shame in running.',
     'st:numb; dmg=1'),
    (37, 25, 'A fierce-looking beast, but neither its attack nor its HP stands out, and a normal party has no trouble '
             'with it.',
     'hp=120; nocast; nost'),
    (63, 26, 'A rabid hound in the colours of fire. Its Flame hurts the whole party, so anyone low on HP is in danger. '
             'Its HP is not high: a Warrior with the {Icebrand} often fells it in one blow.',
     'casts:Flame(damage); weak:ice; good:Icebrand; hp<200'),
    (14, 27, 'A strong early foe, with very high HP and attack for the point where you first meet it. A Magician with '
             'low HP and defense can fall to a single blow. Stop them with {Sleep} and defeat them one at a time. Once '
             'you are stronger, its experience and gil make it a welcome sight.',
     'hp=100; nocast; nost'),
    (15, 28, 'The Ogres\' leader, with even better numbers, so take care early on. Handle it like an Ogre: one at a '
             'time, together. It has only a little more HP than an Ogre, so when both appear, defeat the Chief '
             'first. Its experience and gil are excellent for this point, so fight it whenever you can.',
     'hp=132; nocast'),
    (47, 29, 'A giant that wields many spells. By the Earth Cave its attack is no problem, but its {Blizzara} hurts the '
             'whole party badly, so strike it first. The {Rune Blade} hits it hard. It regains HP each round.',
     'casts:Blizzara; good:Rune Blade; cat:regen'),
    (13, 30, 'A snake met widely on the World Map early on. As its name suggests, its bite poisons: carry plenty of '
             '{Antidote}s before you venture far from Cornelia. Its attack is weak and its blows are no real danger. '
             'When many come, stop them all with {Sleep}.',
     'st:poison; dmg=6'),
    (36, 31, 'A large snake that often comes in groups. Its attack is fairly high. It has no weakness, but {Fira} '
             'beats it without trouble.',
     'noweak; dmg=22; nocast'),
    (96, 32, 'Often comes in groups, but its attack is not high, so there is little danger. Finish them with '
             '{Thundara} and the {Gauntlet}, which casts it too, or simply clear them all with {Thundaga}.',
     'weak:bolt; uses:Gauntlet=Thundara; nocast'),
    (25, 33, 'Small but tough, with a strong attack and high HP, and its sting poisons. When several come, hit them '
             'all with {Fira} or {Thundara} and finish them before the damage mounts.',
     'st:poison; hits=2; hp=84'),
    (97, 34, 'A scorpion of the deep. Apart from its poison there is little to watch for; its HP is low, and a Black '
             'Wizard using the {Gauntlet} can clear the group.',
     'st:poison; weak:bolt; uses:Gauntlet=Thundara; hp<150'),
    (39, 35, 'A beast-man met in the Earth Cave and elsewhere. Its HP and attack are high, but it is about as strong '
             'as an Ogre Chief, so a normal party need not fear it. It gives plenty of experience and gil, so fight '
             'rather than run.',
     'hp=164; nocast'),
    (86, 36, 'Its attack is high for a monster of the Castle of Ordeals, and its HP is not low. Being undead, it is '
             'weak to fire and to {Adia}: when three or more come, hit them all at once. It carries plenty of gil.',
     'cat:undead; weak:fire; gil>1000; nocast'),
    (42, 37, 'A large beast-man, but its attack is not as fearsome as it looks, and its HP only a little high: unless '
             'you are worn out, it is no strong foe. Fire is its weakness, but against one or two, Fight is enough; '
             'save your MP for the boss. It regains HP each round.',
     'weak:fire; cat:regen; nocast'),
    (98, 38, 'A large monster of the deep, but its HP is not high for its looks: like the others there, it falls easily '
             'to {Thundara} or {Thundaga}. It regains HP each round.',
     'weak:bolt; cat:regen; nocast'),
    (26, 39, 'Low HP for the Marsh Cave and no defense, so Fight alone defeats it, if you watch out for blindness. If '
             'someone is blinded, clear them all with {Adia} or {Fira}.',
     'st:blind; df=0; cat:undead; weak:fire'),
    (35, 40, 'Waits in the Northwest Castle, among other places. Its attack is not high, but its blows paralyze, and it '
             'dodges so well that Fight can miss. As with other undead, strike its fire weakness all at once with '
             '{Fira} or {Adia}.',
     'st:numb; ev>80; weak:fire; cat:undead'),
    (72, 41, 'An undead monster whose blows paralyze. It often comes in groups with Wraiths, so strike their fire '
             'weakness with {Dadia} or {Fira} and clear them all.',
     'st:numb; weak:fire; cat:undead'),
    (99, 42, 'A ghost of the deep. Small and frail as it looks, it hits very hard, and its blows paralyze. It is '
             'undead, but the {Adia} the {Light Axe} casts will likely not finish it: spend MP on stronger magic like '
             '{Firaga}, {Dadia} or {Gadia}.',
     'dmg>90; st:numb; cat:undead; weak:fire; uses:Light Axe=Adia'),
    (10, 43, 'Ailments seldom work on it, but its HP is low and Fight alone defeats it easily. There is no need to '
             'strike its fire weakness with {Fire}; if it is a bother, clear them with {Dia}.',
     'hp=20; cat:undead; resist:status; weak:fire'),
    (11, 44, 'Its blows paralyze. Early on, in the Temple of Chaos, it is dangerous: if several members are paralyzed, '
             'the party can be wiped out. Run if need be, or defeat it quickly with {Dia}. Later, around the Marsh '
             'Cave, {Fira} clears them without danger.',
     'st:numb; cat:undead; weak:fire'),
    (24, 45, 'Seen in few places early on, but it returns again and again in the middle dungeons. Its paralyzing '
             'blows are the trouble: early on, clear them with {Fira} or {Adia} before they paralyze anyone.',
     'st:numb; cat:undead; weak:fire'),
    (43, 46, 'Weak numbers for a monster of the Earth Cave, but its blows paralyze. To keep the battle short, clear '
             'them with {Adia} or {Fira}, but save MP for the boss.',
     'st:numb; cat:undead; weak:fire; hp<60'),
    (122, 47, 'Its attack is not high for the last dungeon, and it only fights, so there is little danger. Its HP is '
              'high, so it just takes a while to defeat.',
     'nocast; hp>400'),
    (85, 48, 'Its Earthquake tries to kill the whole party at once, and meeting it too early can hurt. Its HP and '
             'defense are low for a late monster, so focus your attacks and defeat it quickly.',
     'casts:Earthquake(death); hp=200; df<20'),
    (62, 49, 'Its attack is not high for a monster met so late, and its fairly high HP falls fast to {Blizzara} on its '
             'ice weakness. Its defense is high, but with the {Icebrand} even Fight does heavy damage.',
     'weak:ice; good:Icebrand; df>30; nocast'),
    (75, 50, 'Uses many deadly attacks, death and stone among them, but each strikes only one member, so a wipe-out is '
             'unlikely. Its HP is not high: a Warrior or Monk can fell it in one blow.',
     'casts:Glare(death); casts:Glare(stone); casts:Kill; hp<200'),
    (121, 51, 'Has many deadly attacks, instant death and stone among them. You must fight it in the Temple of Chaos, '
              'but by then members wearing a {Ribbon} have little to fear. Its HP is not high, so a normal party wins '
              'with Fight alone. It gives only 1 experience and 1 gil.',
     'casts:Glare(death); casts:Break; exp=1; gil=1; hp<400'),
    (88, 52, 'Its blows poison and its Glare turns to stone. Its HP is very low for the later dungeons: even a White '
             'Wizard can fell one with a single Fight. Its magic defense is low too, so magic clears them without '
             'needing a weakness.',
     'st:poison; casts:Glare(stone); hp<70; mdef<60'),
    (113, 53, 'Often comes in groups and uses paralysis and stone a lot. By now you should have a {Ribbon} or two, but '
              'anyone without one must take care. Clear them with magic on all of them before anyone is stoned. Its HP '
              'is low, so you need not even use its fire weakness.',
     'st:numb; casts:Glare(stone); hp<100; weak:fire'),
    (84, 54, 'Its attack is fair and its blows poison, but its HP is not high. With MP to spare, clear them with '
             '{Thundaga} or {Firaga}. It regains HP each round, and the {Werebuster} strikes it hard.',
     'st:poison; hp=160; cat:regen; good:Werebuster'),
    (89, 55, 'A beast that casts many spells and resists nearly every element. Its spells are weak, but {Sleep} and '
             '{Darkness} are a nuisance, so defeat it early. Despite its resistances its HP is low: even halved, '
             'spells like {Firaga} bring it down, or just Fight.',
     'resist:fire; resist:ice; resist:bolt; casts:Sleep; casts:Darkness; hp=110'),
    (50, 56, 'A giant centipede with high HP and attack, and its bite poisons. It has no weakness but no resistance '
             'either, so {Quake} can defeat a whole group at once.',
     'st:poison; noweak; noresist:earth; hp>200'),
    (73, 57, 'With high HP and no weakness it takes a while. Its magic defense is high and fire and ice work poorly, so '
             'attack with your fighters, helped by {Haste} or {Strike} if needed.',
     'noweak; resist:fire; resist:ice; mdef>150; hp>300'),
    (38, 58, 'Fierce-looking, but as its name suggests it is a cub, and its attack is weak, below an Ogre Chief\'s. '
             'Its HP and defense are not high either, so it is easy to defeat. Yet it gives a lot of experience: always '
             'fight it, in the Giant\'s Cave or wherever you meet it.',
     'dmg=22; nocast; exp>400'),
    (77, 59, 'Fierce as it looks, its attack and defense are low and it is nothing to fear: Fight alone does not take '
             'long.',
     'df<10; nocast'),
    (46, 60, 'Fought as a boss deep in the Earth Cave; later it appears as an ordinary monster with the same numbers. '
             'At that point its heavy blows and paralysis can overwhelm you, so finish it early.\n'
             'Its HP is low for a boss: strike its weakness and it falls in a turn. Warriors with the {Flame Sword}, a '
             'White Magician with {Adia}, a Black Magician with {Fira}. If it strikes first and fells your Black '
             'Magician, keep attacking and heal after the battle.',
     'hp<200; weak:fire; good:Flame Sword; casts:Glare(numb); dmg>70'),
    (116, 61, 'A stronger Vampire. Besides its paralyzing blows it casts attack spells. Its blows are strong and it '
              'often comes in groups, so use {Firaga} freely and clear them; {Dadia} from a White Wizard works well too.',
     'cat:undead; st:numb; casts:Fira; weak:fire'),
    (30, 62, 'Apart from its fairly high HP nothing stands out, and Fight alone is enough. It only fights, with no '
             'poison or paralysis, so stay calm and it is no trouble.',
     'hp=80; nocast; nost'),
    (58, 63, 'Unlike most of Gurgu Volcano\'s monsters, it is not weak to ice: it resists it, and fire too. To hit a '
             'group, use {Thundara}. Its HP is not high; a Black Magician need not use {Thundaga}. Try to defeat it '
             'before it casts {Fira}.',
     'resist:ice; resist:fire; casts:Fira; hp<100'),
]
