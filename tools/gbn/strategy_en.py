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
    (41, 64, 'It hits very hard for the Earth Cave: a Black Magician with low HP can fall to a single blow. Keep the '
             'frail members\' HP high, and strike its fire weakness with {Fira} or {Firaga}.',
     'weak:fire; dmg>60; nocast'),
    (60, 65, 'Gurgu Volcano\'s counterpart to the Earth Element. It hits less hard, and its ice weakness is easy to strike '
             'with {Blizzara}: unless you are worn down, it is nothing to fear.',
     'weak:ice; dmg=50; nocast'),
    (68, 66, 'Its Snowstorm on everyone needs watching, but its HP, attack and defense are all lower than the Red '
             'Dragon\'s, so striking first beats it easily. It is weak to lightning as well as fire: {Thundaga} all '
             'but finishes it in one go.',
     'casts:Snowstorm(damage); weak:fire; weak:bolt; hp=200; dmg=53; df=8'),
    (66, 67, 'One of the toughest monsters of Gurgu Volcano. Its attack is high and its Flame hurts the whole party '
             'badly: two in a row can leave you in ruins. To be safe, have your White Magician cast {Heala} every turn. '
             'Its HP is not high: the {Icebrand} with {Blizzara} can finish it in one turn.',
     'casts:Flame(damage); weak:ice; good:Icebrand; hp<250'),
    (92, 68, 'Dead though it is, a dragon still hits hard, and its blows paralyze. But its HP is not high, and {Firaga} '
             'or {Adia} strike its weaknesses, so it does not take long. Its experience is good for a little '
             'levelling.',
     'st:numb; cat:undead; cat:dragon; weak:fire; exp>2000'),
    (27, 69, 'Its defense is 255: Fight does almost nothing. Attack magic beats it easily, but its experience and gil '
             'are hardly worth the MP. Defeat one for the Bestiary, then run from the rest; on your way to the '
             'Northwest Castle with the {Crown}, don\'t spend MP on it.',
     'df=255; weak:fire; weak:ice; st:poison'),
    (29, 70, 'A Green Slime in other colours, but its defense is low, so Fight works. Instead its attack is high: a '
             'heavy blow even for members with high HP. Fight it if you can, but if several come, use {Thundara}.',
     'df<10; weak:bolt; dmg=30'),
    (44, 71, 'An ochre slime that attacks. It hits about as hard as the Gray Ooze, so no new plan is needed: keep '
             'low-HP members topped up. It lives only in the Earth Cave, so its Bestiary entry is easily missed.',
     'dmg=32; weak:fire; weak:ice'),
    (114, 72, 'A wicked black pudding, hardly fit to eat. Apart from its poison it has no dangerous attacks, but its '
              'defense is 255, so Fight barely works. Clear them with {Firaga} or {Fira}; the {Staff of Sorcery} casts '
              '{Fira} too.',
     'df=255; weak:fire; st:poison; uses:Staff of Sorcery=Fira'),
    (6, 73, 'It looks like a poison spider, but its bite carries no poison, so fight it without worry. Its HP is not '
            'high and it has no weakness: use Fight alone.',
     'nost; noweak; hp=28'),
    (23, 74, 'A poison spider. Its attack is weak and its blows are rarely a threat, but it often poisons. It has no '
             'weakness: until you can fell it in one blow, carry {Antidote}s.',
     'st:poison; dmg=5; noweak'),
    (80, 75, 'A rare monster whose Poison Sting poisons the whole party. If curing them later is a bother, strike first '
             'and defeat it early. Its HP is not high: with enough attack, one turn finishes it.',
     'casts:Poison Sting(poison); hp<200'),
    (48, 76, 'It looks strong, but apart from its high HP and evasion nothing stands out: its attack is about an Ogre '
             'Chief\'s, nothing to fear.',
     'ev>100; hp>200; dmg=23; nocast'),
    (81, 77, 'High attack and defense: meeting it before your class change is dangerous. It has no weakness; if you '
             'cannot do enough damage, think about running.',
     'noweak; dmg=60; df>30'),
    (76, 78, 'Very high attack and defense and no weakness, so it is hard to hurt. In a long battle a member with low '
             'defense can fall, so don\'t rush: keep healing as you fight. All that work earns just 1 gil, so running '
             'is fair.',
     'noweak; gil=1; dmg>90; df>40'),
    (34, 79, 'Its attack is not to be taken lightly, but {Fira} on its fire weakness beats it easily. Its blows can put '
             'members to sleep: in case your Black Magician is stopped, let the White Magician help with {Adia}. Each '
             'gives 300 experience and 300 gil.',
     'weak:fire; st:sleep; exp=300; gil=300; cat:undead'),
    (87, 80, 'Its blows can put members to sleep, stopping them when you least expect it. To end the battle quickly, '
             'use {Dadia} or {Firaga} freely and clear them.',
     'st:sleep; weak:fire; cat:undead'),
    (45, 81, 'Low HP and a feeble attack, but its blows turn to stone, which is very dangerous: the monster to watch '
             'most in the Earth Cave, and later too. Carry plenty of {Golden Needle}s, and when it appears, clear it '
             'with magic on all of them.',
     'st:stone; hp=50; dmg=1'),
    (59, 82, 'A kind of Cockatrice without the stone, but its Glare kills outright, which is very dangerous. Its HP is '
             'low and it is easy to defeat: clear them with {Blizzara} if you can. Anyone it fells needs {Raise} or a '
             'clinic.',
     'casts:Glare(death); weak:ice; hp<50'),
    (78, 83, 'A dragon whose bite poisons. It has no weakness, but its HP is not high: no real trouble. There is no need '
             'to change to the {Wyrmkiller}.',
     'st:poison; noweak; good:Wyrmkiller'),
    (79, 84, 'Unlike the Wyvern it does not poison, but its HP and attack are higher. It has no weakness, so fight '
             'mainly with weapons rather than magic. Its name tempts you to the {Wyrmkiller}, but with a strong weapon '
             'already there is no need.',
     'nost; noweak; hp=260; good:Wyrmkiller'),
    (83, 85, 'A dinosaur of the late lands, with high HP and low defense, yet high magic defense: an odd build. Fight '
             'with weapons, helped by {Strike} or {Haste} while your levels are low.',
     'hp=480; df=10; mdef=200; nocast'),
    (103, 86, 'A stronger Allosaurus with a very high attack: members with low defense take heavy damage. Its HP is '
              'high, but its defense is low, so it falls fast to the blows of a Knight, Ninja and Super Monk together. '
              'Its experience is large: defeat it for the Bestiary and your levels.',
     'dmg>100; df=10; exp>7000; nocast'),
    (51, 87, 'A meat-eating fish of the waters. Fierce as it seems, its attack is not high and it is no danger. If many '
             'come, clear them with {Thundara}.',
     'weak:bolt; dmg=22; nocast'),
    (52, 88, 'Met at the same stage as the Piranha but much stronger, and with no weakness. Most monsters met with it '
             'are weak to lightning, so attack them all with {Thundara} or {Thundaga}.',
     'noweak; hp>170; nocast'),
    (53, 89, 'Much stronger than the Piranha: members with low HP or defense must take care. Its HP is high for a '
             'monster of the water, so strike its lightning weakness with {Thundara} or {Thundaga}.',
     'weak:bolt; hits=2; hp>180'),
    (54, 90, 'One of the hardest hitters on the water: a Black Magician with low HP must take care. Strike its lightning '
             'weakness with {Thundara} or {Thundaga}; if it might fell someone first, equip the {Wyrmkiller} and defeat '
             'them one by one, keeping the Black Magician\'s HP topped up.',
     'weak:bolt; good:Wyrmkiller; dmg=56'),
    (55, 91, 'A huge creature of the water, half plant and half beast. Its HP is fairly high but its attack is weak, and '
             'apart from poison it does nothing dangerous. It is weak to lightning: clear it and the rest with '
             '{Thundara} or {Thundaga}.',
     'st:poison; weak:bolt; dmg=20'),
    (56, 92, 'A stronger Ochu, with more HP and attack. Still nothing but its poisonous blows, but members with low '
             'defense take fair damage, and it is no longer weak to lightning. Its HP is very high, so expect a few '
             'turns. It also lives in the Floating Castle, where it is no longer a threat.',
     'st:poison; noweak; hp>340'),
    (57, 93, 'A strange many-headed dragon. Though met on the water, it is not weak to lightning. The {Wyrmkiller} '
             'strikes its dragon kind for heavy damage.',
     'noweak; cat:dragon; good:Wyrmkiller; nocast'),
    (61, 94, 'Its Flame on everyone is somewhat dangerous, but defeat it early and there is no trouble. Its HP is not '
             'as high as it looks.',
     'casts:Flame(damage); hp<200'),
    (106, 95, 'A robot of the people of the sky, gone wild. Its beam is really just an attack. It can paralyze, but by '
              'now you should have a {Ribbon} or two. Its HP is not high: Fight alone is enough, without {Thundaga}.',
     'st:numb; hp=200; nocast'),
    (115, 96, 'A robot of the Floating Castle that often comes with Guardians. Its attack is very high: even a well '
              'armoured Knight takes fair damage. Even when few come, defeat them quickly, before the damage mounts, with '
              '{Thundaga} or the {Gauntlet}.',
     'dmg>100; weak:bolt; uses:Gauntlet=Thundara; nocast'),
    (100, 97, 'A whirlpool monster. It has no special attacks, but its attack is high: members with low HP must take '
              'care. Its weakness is not lightning but ice, so defeat it with {Blizzaga}.',
     'weak:ice; nocast; dmg>60'),
    (110, 98, 'A whirlwind monster. Its defense is close to 0, but its evasion and HP are high, so it lasts a long '
              'time. If your fighters fell it easily, fine; if not, hit them all with magic like {Firaga}.',
     'df<10; ev>140; hp>350; nocast'),
    (101, 99, 'A sinister serpent-bodied monster. Its attack is next to nothing, but it casts many spells: defeat it '
              'before it inflicts ailments. {Thundaga} on its lightning weakness, the {Gauntlet} and a Knight\'s blows '
              'are enough.',
     'dmg<10; casts:Sleep; casts:Hold; weak:bolt; uses:Gauntlet=Thundara'),
    (111, 100, 'Casts many spells, but members wearing a {Ribbon} shrug off the ailments, and even raised by {Blink} '
               'its defense is low, so your blows land. All your magic works on it too: not a dangerous monster.',
     'casts:Blink; noweak; df<20'),
    (105, 101, 'It breathes Flame and resists fire itself. At a normal level its Flame on everyone is no great threat, '
               'but several in a row are dangerous. If Fight takes too long, strike its ice weakness on them all with '
               '{Blizzaga}.',
     'casts:Flame(damage); resist:fire; weak:ice'),
    (120, 102, 'A higher Chimera of the last dungeon. Its Flame hurts the whole party and its Poison Gas can turn '
               'members to stone, so keep {Golden Needle}s or {Stona} at hand. A normal party beats it with Fight; if '
               'needed, strike its ice weakness with {Blizzaga}.',
     'casts:Flame(damage); casts:Poison Gas(stone); weak:ice'),
    (32, 103, 'It only fights, but its attack is high, so members with low HP must take care, and its defense is high '
              'too: defeating them one by one with Fight is risky. Most magic is halved, but lightning works normally: '
              'let your Black Magician hit them all with {Thundara} while the others keep their HP up.',
     'nocast; dmg=30; df>15; resist:fire; resist:ice; noresist:bolt'),
    (70, 104, 'Its attack is only 1, but its blows can kill outright: extremely dangerous. Its Mind Blast, which '
              'paralyzes the whole party, is a threat too. With the Dark Wizard, the monster to watch most in the Ice '
              'Cave. Its HP is not high: clear them with {Thundaga}.',
     'dmg=1; st:death; casts:Mind Blast(numb); hp<120'),
    (12, 105, 'The first boss you fight. Its HP is high, but its attack is about that of the Temple\'s monsters, and it '
              'only fights: unless you come worn out or at level 1, it is no trouble.\n'
              '{Sleep} works on it, and since it only fights, {Protes} or {Blink} help too, though a quick win needs '
              'none of them. Warriors, Thieves, Monks and Red Magicians Fight, a Black Magician casts {Fire} or '
              '{Thunder}, and the White Magician uses {Cure} only when someone is really in danger.',
     'nocast; noweak; hp=106'),
    (108, 106, 'One of the toughest dragons. Its Poison Gas hurts the whole party, and protecting everyone with magic '
               'takes too long. Strike its ice weakness with {Blizzaga} and defeat it, or thin their numbers, before the '
               'damage mounts; a White Wizard casting {Raheala} every turn keeps you safe.',
     'casts:Poison Gas(damage); weak:ice; resist:earth'),
    (107, 107, 'Waits in the Mirage Tower. Its Lightning on the whole party is fierce: soften it with {Thunder '
               'Barrier}, or keep healing with {Raheala}. When it comes alone, the best plan is the combined blows of a '
               'Knight, Ninja and Super Monk to finish it quickly.',
     'casts:Lightning(damage); resist:bolt; weak:fire'),
    (90, 108, 'A golem should be sturdy, but its defense is only 7, so your blows land well. Its attack is high, so '
              'defeat it before it strikes. Poisonous blows and {Haste}: hardly the ways of a golem.',
     'df=7; st:poison; casts:Haste; dmg>60'),
    (109, 109, 'Like the Clay Golem, its defense is low for its sturdy looks, and its HP is far from high. Its attack is '
               'fairly high, but nothing to fear. It resists magic strongly, so defeat it with Fight.',
     'df=16; hp=200; resist:fire; resist:ice; resist:bolt; casts:Slow'),
    (123, 110, 'A rare monster met only in the Temple of Chaos. Its attack is very high, so a Black Wizard must take '
               'care, and its defense is high too: if Fight does little, use {Thundaga} and the like. A {Ribbon} guards '
               'against its deadly Poison Gas.',
     'dmg>90; df=100; casts:Poison Gas(death); noresist:bolt'),
    (104, 111, 'An evil knight in jet-black armour. It often comes in groups, so with MP to spare, magic on all of them '
               'like {Firaga} is quicker. It has no special attacks, and its attack and defense are average, so Fight '
               'alone is not very dangerous.',
     'nocast; noweak'),
    (112, 112, 'It looks like a fighter, but it is a caster of high-level magic. Rarely, it casts {Kill} or {Flare}, '
               'which are very dangerous. Its HP is not high: clear them with magic like {Firaga} before they do much '
               'harm.',
     'casts:Kill; casts:Flare; hp<200'),
    (33, 113, 'The dark elf king who cursed the elf prince. Posing as the king of the Northwest Castle, he attacks to '
              'take the {Crown}. He casts many strong spells: {Fira} and {Thundara} come seldom, but even one can be '
              'deadly, and {Death} kills outright.\n'
              'No defense stops {Death}, so aim to end it quickly. Warriors, Thieves and Monks just Fight; a Black '
              'Magician casts {Fira} or {Thundara}. The White Magician heals the hurt, or raises the defense of the '
              'frail with {Protes} beforehand.',
     'casts:Fira; casts:Thundara; casts:Death; noweak'),
    (74, 114, 'Knows high-level black magic. {Firaga} and the like, cast again and again, do terrible damage, so being '
              'struck first is very dangerous. In the Ice Cave, it and the Mind Flayer cause sudden disasters, so save '
              'often as you go. Its HP is not high: bring it down at once with {Thundaga}.',
     'casts:Firaga; hp<110; noresist:bolt'),
    (117, 115, 'It calls itself a fighter, but its attack is not high, and its spells are only healing and support. It '
               'does nothing that hurts you badly, so even in a group you can defeat them one by one at leisure.',
     'casts:Curaga; dmg=40'),
    (4, 116, 'Met from north of Cornelia to around the Temple of Chaos. Tough and hard-hitting for that area, and '
             'dangerous in groups. With 64 HP, don\'t hold back your magic. It takes time to defeat, but its experience '
             'is worth it.',
     'hp=64; nocast'),
    (91, 117, 'It dodges well, so Fight can miss, and its Snort can blind a member, lowering their accuracy. {Blizzaga} '
              'on its ice weakness gives you the upper hand; with weapons, use the {Icebrand}.',
     'ev>100; casts:Snort(blind); weak:ice; good:Icebrand'),
    (118, 118, 'Met very rarely in the Floating Castle, always alone. Its attack far exceeds even Tiamat\'s, and its '
                   'Nuclear Attack does terrible damage to the whole party. An ordinary party has no hope of winning '
                   'there: run. It carries the most experience and gil of all monsters, so defeating it again and '
                   'again raises your levels and gil fast.',
     'dmg>120; casts:Nuclear Attack(damage); exp=32000; gil=32000'),
    (49, 119, 'The Fiend that seals the Crystal of Earth. Its numbers are far above the bosses before it: without '
              'striking its weaknesses or strengthening your party, you can fall before you hurt it.\n'
              'It is undead and weak to fire: {Adia}, {Dadia}, {Fira} and {Firaga} work, and the {Rune Blade} strikes '
              'its magic too. Its defense is high, so {Strike} or {Haste} help your fighters, though casting them means '
              'fewer {Firaga}s; with a Red Magician as well, let the Black Magician attack and the Red Magician '
              'support.\n'
              'It hits everyone hard with {Fira}, {Thundara} and {Blizzara}; two in a row can ruin a normal party. '
              'Rather than attack with {Dadia}, the White Magician is safer keeping everyone healed with {Heala}, '
              'joining the attack when Lich is nearly done.',
     'cat:undead; weak:fire; good:Rune Blade; casts:Fira; casts:Thundara; casts:Blizzara; df=40'),
    (124, 120, 'Lich as it was, its magic far greater. {Flare} is more of a threat than its deadly spells, and fire is '
               'no longer its weakness: the first Fiend of the past, and the one to watch most.\n'
               '{Kill} and {Dejon} are deadly, so wear a {Ribbon} against them. {Flare} has no element, so nothing '
               'lessens it: heal at once. A White Wizard is best casting {Raheala} every turn; the {Staff of Healing} '
               'or the {Helm of Healing} help too.\n'
               'Without {Raheala}, just end it fast: {Haste} and {Strike} on your fighters, and the {Giant\'s '
               'Gauntlets}, and a single Fight does huge damage.',
     'casts:Flare; casts:Kill; casts:Dejon; noweak; uses:Staff of Healing=Heal; uses:Helm of Healing=Heal; '
     'uses:Giant\'s Gauntlets=Saber'),
    (67, 121, 'The Fiend that seals the Crystal of Fire. It wields six swords, but its {Fira} on everyone is the '
              'greater threat. Its defense and magic defense are high, so plain attacks take time, and it is not weak '
              'to ice.\n'
              'It is weak to the status element: let a White Magician cast {Silence} and a Black Magician {Sleep} or '
              '{Confuse}. They do not always work, but one hit weakens it greatly: asleep or confused it is helpless, '
              'and silenced it casts no {Fira}.\n'
              'Even its high defense gives way to a Warrior or Monk strengthened by {Strike} and {Haste}; two turns on '
              'them are well spent.',
     'weak:status; casts:Fira; resist:ice; df=50'),
    (125, 122, 'Marilith as it was, its evil magic more beautiful. Fire, lightning and ice are all resisted now, and the '
               'ailments it was weak to no longer work. Still, after Lich\'s {Flare} its attacks are mild.\n'
               'Wear {Ribbon}s against {Death} and the paralysis of {Stun}: when its ailments fail, the turn is yours. '
               'It casts {Firaga}, but a {Ribbon} lessens it. Raise your defense with {Protea}, and use {Strike} and '
               '{Haste} on your fighters: Fight is the way to win.',
     'casts:Death; casts:Stun; casts:Firaga; resist:fire; resist:bolt; resist:ice; noweak'),
    (102, 123, 'The Fiend that seals the Crystal of Water. It only fights or spits Ink, but its attack is high, and Ink '
               'blinds, cutting the power of your blows badly. Its HP is low for a late boss, so with its weakness and '
               'the right support it falls quickly.\n'
               'A {Ribbon} keeps your best fighter from blindness. Strengthen your fighters with {Haste} and {Strike}, '
               'and use the {Giant\'s Gauntlets}, which cast {Saber}. Once they are strong, let your Black Wizard add '
               '{Thundaga} on its lightning weakness.',
     'casts:Ink(blind); weak:bolt; uses:Giant\'s Gauntlets=Saber; hits=8'),
    (126, 124, 'Kraken as it was, more sinister. Lightning is no longer its weakness, and it casts {Thundara} on the '
               'whole party, but that is weak beside Lich\'s {Flare}, and it has no deadly attacks: the safest Fiend of '
               'the past.\n'
               'Ink is its only ailment, so {Ribbon}s on your fighters are enough. One {Thunder Barrier} softens its '
               '{Thundara}. Then strengthen your fighters with {Haste}, {Strike} and the {Giant\'s Gauntlets}, and deal '
               'big damage.',
     'casts:Ink(blind); casts:Thundara; noweak; uses:Giant\'s Gauntlets=Saber'),
    (119, 125, 'The Fiend that seals the Crystal of Wind. It breathes four kinds of attack on the whole party, and most '
               'of your magic is halved, so fight with weapons.\n'
               'Flame, Lightning and Snowstorm are softened by {Fire Barrier}, {Thunder Barrier} and {Cold Barrier}; '
               'for Poison Gas, or attacks before your barriers, a White Wizard can keep healing with {Raheala}. '
               'Strengthen your Knight, Super Monk and Ninja with {Strike}, {Haste} and the {Giant\'s Gauntlets}: with '
               '1000 HP, it falls in a few turns.\n'
               'It is weak to the stone element: {Break}, or {Clouda} from the {Raise Saber}, can defeat it at a '
               'stroke. They do not always work, but they are worth a try.',
     'casts:Flame(damage); casts:Lightning(damage); casts:Snowstorm(damage); casts:Poison Gas(damage); weak:stone; '
     'hp=1000; uses:Raise Saber=Clouda; uses:Giant\'s Gauntlets=Saber'),
    (127, 126, 'Tiamat as it was, more vicious. It still breathes many attacks on the whole party, and unlike before it '
               'is no longer weak to the stone element. Its HP is the highest of the Fiends of the past.\n'
               'It casts {Clouda} now and then, so wear {Ribbon}s against it. A {Ribbon} also lessens its fire, '
               'lightning, ice and poison attacks. With enough MP, a White Wizard casting {Raheala} every turn puts you '
               'right after each attack, and a normal party wins without much trouble.',
     'casts:Clouda; noweak; hp=1100; casts:Flame(damage); casts:Snowstorm(damage)'),
    (128, 127, 'The final foe, behind the Four Fiends sent two thousand years ahead. Its HP is far above any boss, it '
               'resists every element, and it hits terribly hard. It has many attacks on the whole party, some without '
               'an element, so expect heavy damage: make your whole party safe, then strengthen your attackers.\n'
               'This is the last battle: hold nothing back. Wear {Ribbon}s against its Earthquake, which can kill the '
               'whole party, and they lessen most of its attacks too, though not {Flare}.\n'
               'Its blows are strong: on the first turn {Protea} helps, and the {White Robe} casts {Invisia}. Then give '
               'your Knight, Super Monk and Ninja {Haste}, {Strike} and the {Giant\'s Gauntlets}; {Strike} and the '
               'Gauntlets add up when used again. Beware: it can heal itself with {Curaga}.',
     'resist:fire; resist:ice; resist:bolt; resist:earth; casts:Earthquake(death); casts:Flare; casts:Curaga; '
     'uses:White Robe=Invisia; uses:Giant\'s Gauntlets=Saber; hp=2000'),
]
