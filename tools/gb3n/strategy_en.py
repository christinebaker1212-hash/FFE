"""The FF3 Bestiary's Strategy pages: English translations of the 攻略法 (strategy) notes of
"ファイナルファンタジー3 完全攻略" (cour89.com/ff3/monsters/001-197.php), with the author's permission
(docs/credits.md). The site covers the DS / PSP / iOS / Android remake; each note is translated faithfully,
with this project's English names (the names the user's ROM shows; the remake's Flame Rod is FF3's Burning
Staff, and so on). The text stays as the author wrote it; where it speaks of something only the remake has,
or the remake's data differ from the NES data in the user's ROM, the entry's note says what this Game Pak
does (shown on the page after the text, as "Note:").

{Name} is a spell or item of the user's ROM, drawn with its in-game icon (the site marks magic with ● / ○);
the build resolves each against the ROM's names and refuses one it cannot find.

Claims: what the text and note rely on, checked against the user's ROM at build time (strategy.py):
  weak:E / resist:E / absorb:E   element E (holy earth wind fire ice lightning dark) in the monster's weak /
                                 resisted (not also weak) / absorbed elements;  noweak  no weakness at all
  undead                         weak to holy (FF3's undead test: recovery magic and items hurt it)
  st:S                           its attacks can inflict S (poison blind mini silence toad stone death
                                 paralysis sleep confusion gradual-stone);  nost  none
  casts:X                        X is in its special-attack script and its rate is not 0;  nocast  nothing
  drop:I                         item I is in its item set (drops: any of the 8; Steal: the first 4)
  steal:I                        item I is one of the first 4 (the ones Steal can take)
  hp<N / hp>N                    its HP

ENTRIES: (page on the site = the remake's bestiary number, FF3 monster id, text, note, claims)."""

CREDIT = 'Strategy: cour89.com FF3 Kanzen Kouryaku, translated with thanks'   # (the font has no kanji)

ENTRIES = [
    (1, 0x00, "The first monster to appear, when Luneth falls into the hole in the opening. It comes in threes, "
              "but its HP is so low that even Luneth at level 1 can fell it in one blow. Unless your HP is in real "
              "danger, Fight is the only command you need.",
     "Luneth stands for your party's first member here.", "hp<10; nocast"),
    (2, 0x01, "A regular summon in later Final Fantasy games, but in this one an early small fry. Its HP and the "
              "rest are only slightly higher than a Goblin's. It uses no magic at all, so just Fight it.",
     "", "hp<10; nocast"),
    (3, 0x02, "Its abilities are about the same as a Carbuncle's: one of the weakest monsters. Being a floating "
              "monster it does resist earth, but that is no problem at all this early. Attack with Fight and it "
              "falls at once.",
     "Here it does not resist earth.", "hp<10; nocast"),
    (4, 0x03, "It has the highest HP of the monsters in the Altar Cave, and one blow may not fell it. Defeat the "
              "other monsters first, to take even one hit fewer.", "", "hp<20"),
    (5, 0x04, "A large bee carrying poison. Curing poison is a chore if you have no {Poisona}, so finish it in one "
              "blow with {Blizzard} or the like.", "", "st:poison"),
    (6, 0x05, "Its attack is fairly strong, and it is dangerous to meet before your party of four is complete. If "
              "so, heal early, and think about running away when need be.",
     "Here all four travel together from the start.", ""),
    (7, 0x06, "Its attack is strong; fighting it with Luneth alone is suicide. First gather your companions and "
              "equip them properly. Its HP is high too and you will want to deal a lot of damage at once, but if "
              "your levels are still low, fighting with shields equipped is the safer way.",
     "Here all four travel together from the start.", ""),
    (8, 0x07, "Of the monsters in Sasune Left Tower it has no special attack and is a fairly safe foe. When it "
              "appears with Zombies or Dark Eyes, defeat those first to avoid their ailments. Then again, {Cure} "
              "on all the enemies wins in a single turn.", "", "undead; nocast; nost"),
    (9, 0x08, "An undead monster that uses {Blind} to blind you. To save {Eye Drops}, defeat it early with "
              "{Cure}, its weakness. Attacking with {Holy Arrows} works well too.", "", "undead; casts:Blind"),
    (10, 0x09, "An undead monster carrying poison. If you bought {Poisona} in Ur it helps when you are poisoned, "
               "but if you want to keep MP for {Cure}, use an {Antidote}. Better still, cast {Cure} on all the "
               "enemies and defeat them together before they poison you.",
     "Here its attacks do not poison.", "undead; nost"),
    (11, 0x0A, "Its HP is on the low side for the Sealed Cave, but beware: its normal attack can also confuse. If "
               "an ally falls to a friend's attack, do not push on; go back to the spring of revival for now.",
     "Here its attacks do not confuse; it casts {Poison} instead.", "undead; nost; casts:Poison"),
    (12, 0x0B, "A swordsman turned skeleton. It carries a weapon, but its real attack is lower than a Mummy's. "
               "If you are blinded, always cure it with {Eye Drops}.",
     "Here it does not blind.", "undead; nost; nocast"),
    (13, 0x0C, "A copper coin flying about under a curse. Its HP is under 50, so a {Potion} fells it in one go. "
               "Before that, attacking with the {Wightslayer} defeats it easily.", "", "undead; hp<50"),
    (14, 0x0D, "It has the same pattern of actions as a Mummy, but its HP is low, so a {Potion} fells it in one "
               "go. If {Poison} poisons you, curing with an {Antidote} rather than {Poisona} saves your MP.",
     "Here it casts {Blind}, not {Poison}.", "undead; hp<50; casts:Blind"),
    (15, 0x0E, "An undead monster with quite high HP. Let whoever has the {Wightslayer} equipped attack it "
               "first. It is also weak to martial-arts and striking weapons, so a {Staff} or Bronze Knuckles "
               "deal heavy damage too.",
     "Weapon types do not matter here, there are no Bronze Knuckles, and it casts {Blind}.",
     "undead; casts:Blind"),
    (16, 0x0F, "The monster with the highest HP in the Sealed Cave. Here too you will want to strike it first "
               "with the {Wightslayer}. It only appears on B3F (the floor where Djinn is), so if you aim to "
               "complete the Bestiary, take care not to miss it.", "", "undead"),
    (17, 0x10, "A floating creature that uses {Fire}, as its name says. Its magic does full damage to the back "
               "row too, but it lacks the petrifying attack, so it is safer than the other foes. Its HP is lower "
               "than theirs as well; bows and magic defeat it fairly easily.",
     "Here it absorbs fire and is weak to ice and wind.", "casts:Fire; absorb:fire; weak:ice; weak:wind"),
    (18, 0x11, "A monster of average strength on the dragons' mountain. Attack from the back row with bows and "
               "magic, and let the companions who have neither defend: that is the safe way.",
     "Its attacks can slowly turn you to stone.", "st:gradual-stone; weak:wind"),
    (19, 0x12, "A somewhat rare monster that appears only now and then on the dragons' mountain. In FF3 a "
               "{Phoenix Tail} is not sold; apart from chests, this monster's drop is the only way to get one. "
               "When it appears, be sure to get one with the Thief's Steal. Its stats are not far from the other "
               "monsters', but its chance to petrify is high, so beware. Here too bows give you the edge.",
     "Here Steal takes only Potions from it; the Phoenix Tail is a rare drop. It does not petrify; its "
     "Glare confuses.", "drop:Phoenix Tail; nost; casts:Glare(confusion)"),
    (20, 0x13, "Its HP and attack are both the highest of this dungeon's foes. Cut their number early with the "
               "{Great Bow} and {Iron Arrows}. If you can cast {Aero}, do not hold back.", "", "weak:wind"),
    (21, 0x14, "Beware: its physical attacks fairly often also put you to sleep. If your main fighter falls "
               "asleep, have another member take off their weapon and punch them: that wakes them safely. For all "
               "its name, this Basilisk makes no petrifying or paralysing attacks.",
     "Here its attacks do not put you to sleep.", "nost"),
    (22, 0x15, "It has no special attack, but it is the monster with the strongest attack around Canaan, so be "
               "careful. With a Thief or the like in the front row, it is no problem if you strike first and "
               "defeat it; but think about defending when need be.", "", "nocast"),
    (23, 0x16, "Being a plant, it is weak to fire, and {Fire} defeats it quickly. {Blizzard}, on the other hand, "
               "is halved, so take care. If your physical attackers are paralysed, attack with magic.",
     "Here it has no weakness and resists nothing; its touch puts you to sleep, and its Stinking Breath "
     "paralyses.", "noweak; st:sleep; casts:Stinking Breath"),
    (24, 0x18, "A monster the dungeon has you fight while the party is Mini. It has no fewer than three weapon "
               "weaknesses, but your attack is so feeble that they mean nothing. {Thunder} is among the stronger "
               "early attack spells, so you will want to defeat it first if you can. Take extra Black Wizards and "
               "attack with magic, all of you.",
     "Weapon types do not matter here, and it casts no magic.", "nocast"),
    (25, 0x19, "You fight it while the party is Mini, so deal damage with the Black Wizards' attack magic or a "
               "{Burning Staff} and the like. It casts {Blizzard} quite often, so raising your magic defense with "
               "armour is the safe way.",
     "Here it casts no magic.", "nocast"),
    (26, 0x1A, "A lovable squirrel-like monster, but do not take it lightly: its attack can also petrify. Check "
               "that you have a {Golden Needle} before you enter the Temple of Nept. It has no particular "
               "weakness, but a few hits of level 1 black magic are enough to defeat it.",
     "", "st:stone; noweak"),
    (27, 0x1B, "A bat carrying poison, as its name says. It appears only on B2F of the Temple of Nept. It poisons "
               "you quite often, so you will need {Antidote}s ready. Its HP is the lowest of the Temple of Nept's "
               "foes; used as an item, a {Burning Staff} sometimes fells it in one go. Wind is its weakness, so "
               "{Aero} on all the enemies is good too.",
     "Here wind is not its weakness.", "st:poison; noweak"),
    (28, 0x1C, "A monster that appears only on B1F of the Temple of Nept. Its attacks carry no ailment, so it is "
               "one of the safer foes, but beware its magic that hits the whole party. After the battle, heal with "
               "{Cure} on everyone.", "", "nost; casts:Fire"),
    (29, 0x1D, "A monster that appears only on B3F of the Temple of Nept. It uses no magic, but its agility is "
               "high, so it often attacks first, and its poisoning attack is a nuisance. Carry {Antidote}s and "
               "attack calmly with magic. Here too a {Burning Staff} used as an item works well.",
     "Here its attacks do not poison.", "nocast; nost"),
    (30, 0x1E, "Of the monsters in the Temple of Nept it has the highest HP and takes work to defeat. It poisons "
               "you quite often, but put defeating it with a {Burning Staff}, {Thunder} or the like before curing.",
     "Here its attacks do not poison.", "nost"),
    (31, 0x1F, "Its HP is low for a sea monster; even with the Enterprise newly yours you will rarely struggle. "
               "{Thunder} defeats them all at once, and thrusting weapons are a weakness too, so attacking with "
               "daggers or bows gives you the edge. It appears only at sea, so if you aim to complete the "
               "Bestiary, defeat it before the Enterprise is destroyed.",
     "Weapon types do not matter here.", "weak:lightning"),
    (32, 0x20, "A monster with a high chance to poison. If using an {Antidote} or {Poisona} after the battle is a "
               "chore, sweep them away with {Thundara} on all the enemies. It appears only at sea, so if you aim "
               "to complete the Bestiary, defeat it before the Enterprise is destroyed.",
     "", "st:poison; weak:lightning"),
    (33, 0x21, "Its physical attack can paralyse, though the chance is low. To keep your main fighters from "
               "being stopped and putting you in a pinch, defeat it early with {Thunder} or {Thundara}. It appears "
               "only at sea, so if you aim to complete the Bestiary, defeat it before the Enterprise is destroyed.",
     "Here its attacks do not paralyse.", "nost; weak:lightning"),
    (34, 0x22, "It uses Glare with a high chance, bringing on sleep. Its HP is very high for an inner-sea "
               "monster, so if physical attacks struggle to defeat it, strike its weakness with {Thunder} or "
               "{Thundara}. It often drops items with magic effects, and a Thief at job level 31 or more can aim "
               "for a {Bomb Fragment} with Steal. It appears only at sea, so if you aim to complete the Bestiary, "
               "defeat it before the Enterprise is destroyed.",
     "Here it drops healing items (Potion to Elixir), and Steal takes only Potions; its HP is below a "
     "Sahagin's.", "casts:Glare(sleep); weak:lightning; steal:Potion"),
    (35, 0x23, "It has no special attack and its HP is about average, so {Thundara} on all the enemies defeats "
               "it easily. It is handy for raising levels before you go to the Temple of Nept, but take great "
               "care not to go as far as where the Nept Dragon appears. It appears only at sea, so if you aim to "
               "complete the Bestiary, defeat it before the Enterprise is destroyed.",
     "", "nocast; weak:lightning"),
    (36, 0x24, "A monster that appears only on the jutting southern tip of the Floating Continent's outer rim. "
               "Mind its paralysing attacks and strike its fire weakness, and it falls without trouble. Using a "
               "{Burning Staff} as an item saves MP.",
     "Here fire is not its weakness; it resists lightning, and its Stinking Breath paralyses too.",
     "st:paralysis; noweak; resist:lightning; casts:Stinking Breath"),
    (37, 0x25, "A monster that comes out of the chest holding the {Wightslayer} in Sasune Left Tower. It is not "
               "a boss, but it is stronger than the Land Turtle. Nor is it undead, so recovery does not work on "
               "it. It casts {Fire} on the whole party, so right after that be sure you can heal everyone with "
               "{Cure}. Watch only that your MP does not run out, and a few turns of {Blizzard}, {Holy Arrows} "
               "and the like should defeat it. By the time you reach the lands around Tokkul, even several at "
               "once will no longer be a problem.",
     "Here it casts no magic.", "nocast"),
    (38, 0x26, "A monster that appears only on the jutting southern tip of the Floating Continent's outer rim. "
               "It has no elemental weakness, so it is dangerous to meet soon after you get the Enterprise. Then "
               "heal early with {Cura} and the like while you wear it down steadily.", "", "noweak"),
    (39, 0x27, "A monster that appears only on the jutting southern tip of the Floating Continent's outer rim. "
               "Its chance to poison is high, and without an {Antidote} or {Poisona} you stay in danger after the "
               "battle too. With magic, {Aero} strikes its weakness; with physical attacks, daggers and bows.",
     "Here it has no weakness.", "st:poison; noweak"),
    (40, 0x28, "As its name says, a specialist in physical attacks. Its HP is low for the monsters around "
               "Tokkul, but it has no elemental weakness. Attack it steadily to wear it down.", "",
     "noweak; nocast"),
    (41, 0x29, "A monster that often uses Glare to put you to sleep. You will want to defeat it early, striking "
               "first with {Aero}, daggers, bows and the like.", "", "casts:Glare(sleep); weak:wind"),
    (42, 0x2A, "Its HP and attack are both high for this area; it is plainly a cut above the Knocker. It is weak "
               "to lightning, so {Thunder}, or a {Shining Staff} used as an item, defeats it smoothly.",
     "Here it has no weakness.", "noweak"),
    (43, 0x2B, "A monster poking its face out of the ground. It has no special attack and no elemental weakness "
               "or the like; apart from somewhat high HP, its stats are standard. Defeat it with level 3 black "
               "magic if need be.", "", "noweak; nocast"),
    (44, 0x2C, "About one time in three it uses Glare and puts you to sleep. If you meet it while your levels are "
               "low you have no time to wake a sleeping ally, so defeat it early with level 3 black magic or the "
               "like.", "Here it uses Glare about one turn in two.", "casts:Glare(sleep)"),
    (45, 0x2D, "At this stage you have no way to cure paralysis, and being stopped is very dangerous. It is safer "
               "to strike its weakness with {Fira} or the like and defeat it in one blow.",
     "Here it has no weakness; its Stinking Breath paralyses too.",
     "st:paralysis; noweak; casts:Stinking Breath"),
    (46, 0x2E, "A monster with a low encounter rate, a little troublesome when you complete the Bestiary. "
               "Martial-arts and striking attacks are halved, so a Monk is at a disadvantage. Slashing, on the "
               "other hand, is its weakness, so fight it with a Warrior or Knight. For the wizard jobs a "
               "{Burning Staff} is handy, or {Fira} if your MP allows.",
     "Weapon types do not matter here, and it has no elemental weakness.",
     "noweak"),
    (47, 0x2F, "An ominous spider monster, but its attacks carry no poison; it attacks only with a plain Fight. "
               "Like the other monsters of the Floating Continent's rim its attack is high, so you will want to "
               "strike its fire weakness and defeat it early. {Fira} is handy, but using a {Burning Staff} as an "
               "item saves MP.",
     "Here fire is not its weakness.", "nost; noweak; nocast"),
    (48, 0x30, "It only attacks physically, but it is a monster of the Floating Continent's rim after all, so it "
               "is dangerous to meet early. It has no elemental weakness either, so take care not to spend long "
               "defeating it. Use level 3 black magic, or make it harmless with {Minimum} or {Toad}.", "",
     "noweak; nocast"),
    (49, 0x31, "A dangerous foe: it casts attack magic, and its physical attack can also silence. It is weak to "
               "every weapon but martial-arts ones, so any job but a Monk deals heavy damage with physical "
               "attacks too. If you have a Warrior, one Advance should fell it.",
     "Here its attacks do not silence, and weapon types do not matter here; it casts {Fire}, "
     "{Blizzard}, {Sleep}, {Poison} and {Blind}.", "nost; casts:Fire; casts:Sleep"),
    (50, 0x32, "A monster with almost the same stats and pattern of actions as the Pygman, but it appears over a "
               "wider part of the Tower of Owen. Met near the top floor it is no great foe. Still, when a "
               "silencing attack hits, cure it quickly with an {Echo Herb}.",
     "Here its attacks do not silence; it casts {Blizzara}, {Toad}, {Poison} and {Blind}.",
     "nost; casts:Blizzara; casts:Toad"),
    (51, 0x33, "A small bat, but its HP is not low. When it hits, it poisons you nearly one time in five. If you "
               "want to save even a little healing MP, use an {Antidote} before {Poisona}. It flies in the air, so "
               "{Aero} works well.",
     "Here its attacks do not poison, and it has no weakness.", "nost; noweak"),
    (52, 0x34, "A dangerous monster: silence from {Silence}, heavy damage from {Blizzara}, and, though the chance "
               "is low, a petrifying attack too. It casts {Silence} on the whole party, so several members are "
               "silenced at once. If you run short of {Echo Herb}s, do not push it; come back another time.",
     "Here its attacks do not petrify.", "casts:Silence; casts:Blizzara; nost"),
    (53, 0x35, "A rare monster that appears only on the Tower of Owen's first floor. It has high HP and attack, "
               "and its physical attacks can confuse, so if in doubt, clear it away early with {Aero}.",
     "Here its attacks do not confuse, and it has no weakness.", "nost; noweak"),
    (54, 0x36, "A monster that is only a face. It does nothing but make physical attacks that can silence. It has "
               "the highest HP of the small fry in the Tower of Owen, so if physical attacks alone struggle to "
               "defeat it, use attack magic. It floats in the air, but wind is not its weakness.",
     "Here its attacks do not silence.", "nost; noweak"),
    (55, 0x37, "A bomb monster that, once its HP falls below 190, self-destructs half the time. Self-Destruct is "
               "very strong and may knock a member out in one hit, so defeat it in one go, using a {Freezing "
               "Staff} as an item and the like. When you fight three of them in the Altar Cave (the Mognet "
               "event), {Blizzara} on all of them works well. It sometimes drops the precious {Bomb's Right Arm}.",
     "Here it may self-destruct on any turn, half the time, whatever its HP. Its weakness is fire, not ice, "
     "and there is no Mognet event.",
     "casts:Self-Destruct; weak:fire; drop:Bomb's Right Arm"),
    (56, 0x38, "Its physical attack can petrify, and fairly often turns you to stone; without a {Golden Needle} it "
               "is a frightening foe. It resists fire too, so if you have the {Salamander Sword} equipped, change "
               "weapons. It casts {Blizzard} as well, but against members wearing the {Wizard's Garb} that is "
               "hardly a problem.",
     "Here its attacks do not petrify, and it does not resist fire.", "nost; casts:Blizzard"),
    (57, 0x39, "A monster that turns you to stone not only with physical attacks but with Glare too. If you take "
               "long to defeat it, the {Golden Needle}s you find at the underground lake may not be enough. It has "
               "no weakness, but a {Freezing Staff} or {Shining Staff} also deals heavy damage.",
     "Its attacks petrify slowly; it resists earth, and it drops Golden Needles.",
     "st:gradual-stone; casts:Glare(stone); noweak; resist:earth; drop:Golden Needle"),
    (58, 0x3A, "A monster with no special attack and two elemental weaknesses and two resistances. Attacking "
               "with Light Arrows strikes both weaknesses for four times the damage. Usually, using a {Shining "
               "Staff} as an item is enough.",
     "Here its only weakness is lightning: {Thunder Arrows} strike it.",
     "weak:lightning; nocast"),
    (59, 0x3B, "It inflicts no ailment, and its {Blizzard} is no great threat, so there is no reason to struggle "
               "with it. Use a {Shining Staff} as an item, or attack with two {Serpent Sword}s and the like, and it "
               "falls easily.", "", "nost; casts:Blizzard; weak:lightning"),
    (60, 0x3C, "More than its paralysing attack, its Stinking Breath, which brings on all sorts of ailments, is the "
               "threat. It too is weak to lightning, so defeat it quickly with a {Shining Staff}'s effect or two "
               "{Serpent Sword}s and the like.",
     "Here its Stinking Breath paralyses only.", "st:paralysis; casts:Stinking Breath; weak:lightning"),
    (61, 0x3D, "A stronger kind of Bomb, and Self-Destruct is the threat again. Its HP is not very high, so a "
               "{Freezing Staff} used as an item fells it almost in one blow. If it drops a {Bomb's Right Arm}, "
               "you are lucky. If need be, get one with the Steal of a Thief raised to job level 31 or more.",
     "Its weakness is fire, not ice; Steal can take a {Bomb Fragment} from it, but not the Right Arm.",
     "casts:Self-Destruct; weak:fire; drop:Bomb's Right Arm; steal:Bomb Fragment"),
    (62, 0x3E, "It only attacks physically, but it petrifies fairly often, so beware. That ice is not its "
               "weakness is a nuisance too. Calmly attack with anything but fire and cut down their number.",
     "Here ice is its weakness, and its attacks petrify slowly.", "st:gradual-stone; weak:ice"),
    (63, 0x3F, "Its physical attacks may put you to sleep, but ice is its weakness, so two members using a "
               "{Freezing Staff} as an item defeat it easily.",
     "Here its attacks do not put you to sleep.", "weak:ice; nost"),
    (64, 0x40, "A giant turtle monster. It appears alone, so with two members using a {Freezing Staff} as an item "
               "to strike its weakness, even its high HP falls without trouble. If it hits the whole party with "
               "{Fira}, do not forget to heal after the battle.",
     "Here it casts no magic.", "weak:ice; nocast"),
    (65, 0x41, "It halves martial-arts and striking attacks, so the Monk finds it hard going. It too is weak to "
               "ice, so a {Freezing Staff}'s effect defeats it easily.",
     "Here its weakness is fire, not ice: use a {Burning Staff}. Weapon types do not matter here.",
     "weak:fire"),
    (66, 0x42, "An undead monster that inflicts three kinds of ailment. {Cure} works well too, but attacking with "
               "the Geomancer's Terrain saves MP. If you have no magic or items to cure poison and blindness, you "
               "must go back to the prison and examine the jar of healing, so take care. It appears only in "
               "Hein's castle, so if you aim to complete the Bestiary, defeat it before you fight Hein.",
     "Here its attacks confuse, and its Glare puts you to sleep.",
     "undead; st:confusion; casts:Glare(sleep)"),
    (67, 0x43, "Its attacks can confuse. Its HP is higher than a Pharaoh's, and one Terrain will rarely defeat it. "
               "It is undead, so attack with {Cure} when need be. It appears only in Hein's castle, so if you aim "
               "to complete the Bestiary, defeat it before you fight Hein.",
     "Here its attacks do not confuse.", "undead; nost; hp>160"),
    (68, 0x44, "Both its physical attack and its Glare confuse, and a hit is a nuisance. It appears only alone, so "
               "if you defeat it quickly, firing off Terrain and the like, it is no problem. It appears only with "
               "a low chance in the later part of Hein's castle, and if you finish the game having missed it, the "
               "Bestiary can never be completed. Wait patiently for it on 4F-5F of Hein's castle.",
     "Here only its Glare confuses.", "casts:Glare(confusion); nost"),
    (69, 0x45, "A monster you meet in the first part of Hein's castle, and also by talking to the soldier in "
               "disguise in the prison. It always appears alone, has no special attack, and its HP and attack are "
               "only a little high, so firing off Terrain wears it down without trouble. The items it drops are "
               "all arrows; very rarely it drops {Yoichi's Arrows}. But you get only one, so it is not worth "
               "chasing.", "", "nocast; drop:Yoichi's Arrows"),
    (70, 0x46, "A monster that appears only in certain rooms on 3F of Hein's castle (the small rooms with chests "
               "left and right and so on). It is very easy to miss, so if you aim for a 100% complete Bestiary, "
               "be sure to fight it. It appears only alone, but its HP is all of 1000, and acting twice a turn it "
               "may aim at the same member twice: a rather dangerous monster. For all its looks it is not undead, "
               "and it has no weakness. Binding it with {Sleep} or {Confuse} and then dealing damage with Terrain "
               "is the safe way.",
     "Here its HP is 350.", "noweak; hp<400"),
    (71, 0x47, "It uses {Fire}, but not with any power to fear. Its HP is low for an outer-sea monster, and it "
               "falls easily even without {Thundara} and the like. It appears only at sea, so if you aim to "
               "complete the Bestiary, defeat it before the Enterprise is destroyed.",
     "Here it casts no magic.", "nocast; weak:lightning"),
    (72, 0x48, "A female foe, yet a specialist in physical attacks. Its HP is fairly high, so if physical attacks "
               "alone struggle to defeat it, strike its weakness with {Thundara} and the like. You can also make "
               "it harmless with {Minimum} or {Toad}. It appears only at sea, so if you aim to complete the "
               "Bestiary, defeat it before the Enterprise is destroyed.", "", "nocast; weak:lightning"),
    (73, 0x49, "A monster that attacks with {Thunder} although it is weak to lightning. Its HP is not very high, "
               "so defeating it with physical attacks alone is not hard. It appears only at sea, so if you aim to "
               "complete the Bestiary, defeat it before the Enterprise is destroyed.",
     "Here it casts no magic.", "nocast; weak:lightning"),
    (74, 0x4A, "A tough foe with by far the highest HP and attack of the monsters in the Floating Continent's "
               "outer sea, and it attacks twice besides. Better to fight it as if it were a boss. It too is weak "
               "to lightning, so do not hesitate: defeat it early with {Thundara}. If it looks like taking long, "
               "the safe way is a White Wizard always healing everyone with {Cura}. It appears only at sea, so if "
               "you aim to complete the Bestiary, defeat it before the Enterprise is destroyed.",
     "Here its HP is close to the other sea monsters'.", "weak:lightning"),
    (75, 0x4B, "Its physical attack petrifies with a fairly high chance. It has no elemental weakness either: a "
               "monster to watch out for above all in the Cave of Water. If you are petrified before you have "
               "worn down the enemy's HP, it is safer not to put it off but to use a {Golden Needle} even during "
               "the battle.", "Its attacks petrify slowly.", "st:gradual-stone; noweak"),
    (76, 0x4C, "A monster with a high chance to poison. Still, it is less dangerous than petrification or "
               "paralysis, and its HP is low, so it is an easy foe. Attack it with a {Shining Staff} used as an "
               "item.", "Its weakness here is fire, so a {Burning Staff} serves better.", "st:poison; weak:fire"),
    (77, 0x4D, "It has no elemental weakness, so it takes a little time to defeat. It has no special attack at "
               "all, so defeat the monsters that make dangerous attacks such as paralysis first.", "",
     "noweak; nocast; nost"),
    (78, 0x4E, "A dangerous foe that often appears in threes and paralyses with physical attacks. A {Shining "
               "Staff} strikes its weakness, but depending on the situation think about {Thundara} on all the "
               "enemies too.", "", "st:paralysis; weak:lightning"),
    (79, 0x4F, "In the Cave of Water, where the monsters attack only physically, it is the one user of attack "
               "magic. Its {Blizzard} is not very strong, but its HP and attack are higher than the other "
               "monsters', and again you will want to strike its lightning weakness to defeat it.",
     "Here it casts no magic.", "nocast; weak:lightning"),
    (80, 0x50, "Like the Tarantula, an ominous spider monster, but there is no fear of being poisoned. Its stats "
               "have nothing worth noting either; strike its fire weakness and it falls fairly easily.",
     "Its weakness here is lightning, not fire.", "nost; weak:lightning"),
    (81, 0x51, "A frog monster moving about the sewers. Besides normal encounters, four at once appear in the "
               "event battle where the four old men are attacked. It is small, but its attack and defense are "
               "about standard, so you will want to use its lightning weakness to defeat it. Against four, "
               "{Thundara} is handy.", "", "weak:lightning"),
    (82, 0x52, "It has no special attack, but its attack is high, so take care. With no elemental weakness there "
               "is no especially good way to attack it, but a Magic Knight attacking from the back row with "
               "Darkness is safe.", "Magic Knights have no Darkness command here.", "noweak; nocast"),
    (83, 0x53, "Its Glare, which confuses, is more of a threat than its paralysing physical attack. It uses Glare "
               "with a fairly high chance, so it is dangerous unless you defeat it early with {Thundara} or the "
               "like. If your main fighter is confused, a member with low attack taking off their weapon and "
               "punching them gets them back on their feet a little more safely.", "",
     "st:paralysis; casts:Glare(confusion); weak:lightning"),
    (84, 0x54, "A monster that breathes Stinking Breath to inflict all sorts of ailments on one member. Like all "
               "slimes, martial-arts and striking attacks hardly work, so a Monk or Viking is at a disadvantage, "
               "and so is a Thief with a {Boomerang} equipped. A Knight's or Magic Knight's weapon, or {Fira}, "
               "deals heavy damage.",
     "Here wind is its weakness and weapon types do not matter; its Stinking Breath "
     "paralyses.", "casts:Stinking Breath; weak:wind"),
    (85, 0x55, "An animal monster that hops about. It uses {Blind} fairly often to blind you. If using {Eye "
               "Drops} and the like after the battle is a chore, defeat it early, with a high-HP Magic Knight "
               "using Darkness or the like.",
     "Here it casts {Blind} only now and then; Magic Knights have no Darkness here.", "casts:Blind"),
    (86, 0x56, "An odd one out among the salamanders: it too breathes Fire Breath for heavy damage to the whole "
               "party. Members with low magic defense must take special care. It acts twice a turn and its HP "
               "and attack are very high: strong enough to appear boldly on its own. It is weak to ice, so now is "
               "the time to use {Blizzaga}.",
     "Here it casts {Fira}, {Blizzara} and {Thundara}, and absorbs fire.",
     "weak:ice; absorb:fire; casts:Fira; casts:Blizzara; casts:Thundara"),
    (87, 0x57, "A troublesome monster that puts you to sleep with physical attacks. Before you are put to sleep, "
               "strike its ice weakness with {Blizzara} or the like, or defeat it with the Magic Knight's "
               "Darkness or the like.",
     "Here it has no weakness, and Magic Knights have no Darkness here.", "st:sleep; noweak"),
    (88, 0x58, "It attacks with level 3 black magic. Volleys of magic in a back attack are very dangerous, so keep "
               "your HP well up where it appears. Every attack element but martial arts is a weakness, so "
               "attacking with a high-attack job defeats it easily.",
     "Weapon types do not matter here.", "casts:Fira; casts:Blizzara; casts:Thundara"),
    (89, 0x59, "A monster that appears only on 2F of Goldor's manor (the floor with the chests). Confusion from its "
               "physical attack and its {Toad} are a real nuisance, and its {Blizzara} is dangerous too. When it "
               "appears, defeat it early with Darkness or the like.",
     "Here its attacks do not confuse; Magic Knights have no Darkness here.", "nost; casts:Toad; casts:Blizzara"),
    (90, 0x5A, "It has no special attack and two elemental weaknesses, so it is a fairly easy, safe monster to "
               "defeat. The Thunder Spear strikes both weaknesses for four times the damage, but Darkness or "
               "Terrain defeat it well enough.",
     "Here it has no weakness and resists lightning, so leave the Thunder Spear; Magic Knights have no Darkness here.",
     "nocast; noweak; resist:lightning"),
    (91, 0x5B, "Its {Thunder} is little problem, but its physical attack is strong, and a critical hit deals "
               "heavy damage. The Geomancer, with low defense, must take special care. Its HP is high too: a foe "
               "you will want to defeat early with Darkness again and again.",
     "Magic Knights have no Darkness here.", "casts:Thunder; resist:lightning"),
    (92, 0x5C, "A mysterious bear said to have a golden body. Its attack is the highest of the small fry in "
               "Goldor's manor, so a Geomancer and the like take heavy damage even in the back row. Again you "
               "will want to clear it away early with Darkness or the like.",
     "Here it also casts {Break}; Magic Knights have no Darkness here.", "casts:Break"),
    (93, 0x5D, "It is clad in armour, but its defense is not especially high, and the {Thunder} it uses is not "
               "very strong. Deal damage with Darkness or Terrain.",
     "Here it casts no magic; Magic Knights have no Darkness here.", "nocast"),
    (94, 0x5E, "Quick on its feet, it often strikes first, putting you to sleep with physical attacks and "
               "confusing you with Glare. Both ailments are cured by physical attacks, so it is safe to take off "
               "your weapon and attack the sleeping or confused ally.",
     "Here its attacks confuse rather than put you to sleep.", "st:confusion; casts:Glare(confusion)"),
    (95, 0x5F, "A beast, yet a clever monster that uses much magic. Volleys of level 3 attack magic are "
               "especially dangerous, so you should defeat it early. Every weapon element but martial arts is a "
               "weakness, so attacking with swords, spears and the like deals heavy damage.",
     "Weapon types do not matter here; it also casts {Break} and {Shade}.",
     "casts:Fira; casts:Break; casts:Shade"),
    (96, 0x60, "A monster that often poisons you, but otherwise it makes no especially dangerous attack. Defeat "
               "the other monsters first; curing the poison after the battle is enough. It holds a {Tengu's "
               "Yawn}, hugely powerful against Garuda, but to steal it a Thief's job level must reach 99, so do "
               "not count on it much.",
     "Here any Thief can steal it: of its items Steal takes the {Tengu's Yawn} most often.",
     "st:poison; steal:Tengu's Yawn"),
    (97, 0x61, "A dangerous monster that often petrifies with its physical attacks. Although its picture flies in "
               "the air, thrusting and wind are not its weaknesses. If you have no {Golden Needle}, attack and "
               "defeat it before all else.",
     "Here its attacks do not petrify.", "nost; noweak"),
    (98, 0x62, "A monster that uses level 3 attack magic and deals heavy damage. Leaving it for later is "
               "dangerous, but it is weak to many weapon elements, so concentrating the physical attacks of a "
               "Knight, Magic Knight and the like defeats it swiftly. It also holds an {Arctic Wind}, useful "
               "against Garuda, so if need be have a Thief of job level 31 or more use Steal.",
     "Weapon types do not matter here, and any Thief can steal it, at any job level.",
     "casts:Fira; casts:Blizzara; casts:Thundara; steal:Arctic Wind"),
    (99, 0x64, "A monster that blinds with its attacks nearly one time in five. A slow Knight and the like may be "
               "blinded first and stop hitting, so attacking mainly with magic is one way.",
     "Here its attacks do not blind.", "nost"),
    (100, 0x65, "When it attacks with {Blizzara} it is a threat to members with low magic defense. It has three "
                "elemental weaknesses, so striking any of them defeats it early. Attacking with a spear strikes "
                "two weaknesses at once for four times the damage.",
     "Here its only weakness is fire; it absorbs ice and wind, and weapon types do not matter.",
     "casts:Blizzara; weak:fire; absorb:ice; absorb:wind"),
    (101, 0x67, "It has no special attack and its HP is not very high: one of the weaker monsters of the skies. "
                "With a Dragon Knight it is easily settled.", "", "nocast; weak:wind"),
    (102, 0x68, "A strong foe that acts twice a turn and whose attacks can confuse. It halves striking attacks, "
                "so a Monk or Viking is at a disadvantage. Again, striking its weakness twice over with a spear "
                "is the way. If you have learned it already, {Aeroga} works well too.",
     "Here its attacks do not confuse, and weapon types do not matter.", "nost; weak:wind"),
    (103, 0x69, "Its attack is a little high, but its attacks carry no added effect, so you can fight it fairly "
                "safely. Attacking with spears defeats it easily.", "", "nost; weak:wind"),
    (104, 0x6A, "It appears in the sky, but wind is not its weakness and earth works on it normally. So a spear "
                "cannot strike two weaknesses, but it is weak to thrusting, so you can still expect heavy damage. "
                "Mind that its physical attack can petrify. Members wearing the {Rune Bracelet} are safe.",
     "Weapon types do not matter here; its attacks petrify slowly.", "noweak; st:gradual-stone"),
    (105, 0x6B, "A monster whose sleep-inducing attacks are a nuisance. The party is Mini, so it is troublesome "
                "if your attackers are put to sleep. Its HP is low and it resists nothing, so if you strike first "
                "there should be no problem.", "", "st:sleep"),
    (106, 0x6C, "It petrifies you with {Breakga}, so you will want to defeat it early. It resists earth, so take "
                "care if you are using a Geomancer. Still, its HP is low, so two hits of Rockslide or Earthquake "
                "are enough. A Thief of job level 31 or more can sometimes steal the precious {Bomb's Right Arm}.",
     "Any Thief can steal it, at any job level.",
     "casts:Breakga; resist:earth; steal:Bomb's Right Arm"),
    (107, 0x6D, "A fairly safe monster with no special attack. Its HP is the second highest of this dungeon's "
                "foes, but by a tiny margin, so Darkness, Terrain, {Firaga} and the like sweep them away.",
     "Magic Knights have no Darkness here.", "nocast"),
    (108, 0x6E, "Its HP is the top of the monsters in the Cave of the Circle, but still a number {Firaga} can "
                "defeat all together. It makes no special attack either, so it is no foe to fear. A Thief of job "
                "level 31 or more can sometimes steal a {Bomb's Right Arm}.",
     "Here the Mage Flyer has more HP, and any Thief can steal the Right Arm.",
     "nocast; steal:Bomb's Right Arm"),
    (109, 0x6F, "It uses nothing but level 3 attack magic. It readily hits the whole party, so it may be called "
                "the most dangerous monster in the Cave of the Circle. Still, its HP is low, so if you strike "
                "first with {Firaga}, Darkness or the like, you sweep them away without trouble. Take care: the "
                "Rockslide and Earthquake of the Geomancer's Terrain are halved.",
     "Here its HP is 555, the most in the cave, and it does not resist earth; Magic Knights have no Darkness here.",
     "casts:Fira; casts:Blizzara; casts:Thundara; hp>500"),
    (110, 0x70, "It often appears three at once, and it is dangerous when two or more cast {Blizzara} one after "
                "another. Use {Thundara}, Darkness or the like first, and defeat them together.",
     "Here it casts no magic; Magic Knights have no Darkness here.", "nocast"),
    (111, 0x71, "Of the sea-floor monsters its HP and attack are lower than the others', and it has nothing going "
                "for it. Attacking with a Thunder Lance and the like strikes its weakness.",
     "Here it has no weakness.", "noweak; nocast"),
    (113, 0x73, "An ordinary monster with no special attack and no stat that stands out. Leaving it for later is "
                "no problem. With physical attacks the {Thunder Spear} works well; with magic, {Thundara} and the "
                "like.", "Here it has no weakness.", "noweak; nocast"),
    (114, 0x74, "It readily appears three at once, and volleys of {Blizzara} are dangerous. A party of jobs with "
                "low magic defense can have its HP worn away in no time. Strike their weakness all together with "
                "{Thundara} and the like.",
     "Here it casts no magic and has no weakness.", "nocast; noweak"),
    (115, 0x82, "A monster that lives in the undersea cave yet is not weak to lightning. Its {Fira} on the whole "
                "party is a nuisance too. Attack them all with the Magic Knight's Darkness. Attacking with the "
                "Dragon Knight's {Wind Spear} deals four times the damage.",
     "Here it casts no magic and has no weakness; Magic Knights have no Darkness here.", "noweak; nocast"),
    (116, 0x83, "When three appear and fire off {Blizzara}, it is dangerous. Then you will want to clear them "
                "away early, with {Thundaga}, Darkness or the like first.",
     "Here it casts no magic; Magic Knights have no Darkness here.", "nocast; weak:lightning"),
    (117, 0x84, "It has no special attack, so with everyone in the back row you can defeat it without taking much "
                "damage. Attacking with {Thundaga} or Darkness defeats it smoothly.",
     "Magic Knights have no Darkness here.", "nocast; weak:lightning"),
    (118, 0x85, "It has no special attack and its HP is on the low side for the undersea cave's foes, so one "
                "Darkness may clear it away.",
     "Here its HP is a little above the cave's other foes'; Magic Knights have no Darkness here.", "nocast"),
    (119, 0x86, "A monster with no character: its only action is Fight. Quite often one Darkness defeats it.",
     "Magic Knights have no Darkness here.", "nocast"),
    (120, 0x87, "It has the highest HP of the undersea cave's normal monsters, so defeat it with Darkness and "
                "{Thundara} together. If you can, you will want to defeat it before you take a {Blizzara}.",
     "Here it casts no magic and has no weakness; Magic Knights have no Darkness here.", "nocast; noweak"),
    (121, 0x7D, "It has no special attack, but it readily appears in threes. The Magic Knight's Darkness, "
                "attacking them all, is the recommended way.", "Magic Knights have no Darkness here.", "nocast"),
    (122, 0x7E, "A monster that readily appears with Fachans. Its attack is slightly high, but it has no special "
                "attack, so if you use single-target attacks, defeat the Fachans, with their troublesome "
                "{Breakga}, first.", "", "nocast"),
    (123, 0x7F, "Being petrified by its {Breakga} is dangerous. Defeat it before the Boss Trolls that come with "
                "it. Then again, attacking them all with Darkness or the like defeats them together.",
     "Magic Knights have no Darkness here.", "casts:Breakga"),
    (124, 0x80, "It always appears alone, but it is a strong foe with all of 4000 HP that attacks twice: the most "
                "dangerous monster in the Saronia underground maze. With everyone in the back row beforehand, "
                "there is less danger of a member falling even if the same one is attacked twice in a row. Then "
                "a few rounds of {Thundara}, Darkness and the like should defeat it fairly safely. Even a White "
                "Wizard deals heavy damage using a {Shining Staff} as an item.",
     "Here its HP is 1120 and it has no weakness; Magic Knights have no Darkness here.", "noweak; hp>1000"),
    (125, 0x81, "A monster that appears only on 2F and 4F of the Saronia underground maze. It is easy to miss, so "
                "check for it if you aim to complete the Bestiary. It uses {Blizzara}, but that is no great "
                "threat. Like the other foes, Darkness and the like defeat it without trouble.",
     "Here it casts no magic; Magic Knights have no Darkness here.", "nocast"),
    (126, 0x75, "A monster with all of 5000 HP, and a high attack too. Flying as it does, thrusting and wind work "
                "well. With weapons that strike its weakness, such as the {Air Knife} or the Trident, dual-wielded, "
                "one blow defeats it.",
     "Here its HP is 1250, and weapon types do not matter.", "weak:wind; hp>1000"),
    (127, 0x76, "A dangerous monster that often uses Thunderbolt, as Garuda did. It sometimes appears three at "
                "once, and three Thunderbolts in a row in a back attack put you in a fix in no time. Its HP is not "
                "very high, so calmly defeat them one at a time, surely.", "", "casts:Thunderbolt"),
    (128, 0x77, "It has no way to attack but Fight: a fairly weak monster for the Temple of Time. Even without "
                "striking its lightning weakness, a dual-wielding Thief or a Dragon Knight defeats it easily.",
     "Here it has no weakness.", "nocast; noweak"),
    (129, 0x78, "It looks as if it might breathe fire, but it is a monster of physical attacks only. A Dragon "
                "Knight's spear strikes its weakness twice over for four times the damage, and defeats it easily.",
     "Weapon types do not matter here.", "nocast; weak:wind"),
    (130, 0x79, "In ability, think of it as a Wyvern with higher attack and HP. It too is weak to thrusting and "
                "wind, so a Dragon Knight equipped with the Trident and Heavy Lance attacks well. A Thief's {Air "
                "Knife} fells it in one blow too.",
     "Here it has no weakness, and weapon types do not matter.", "noweak; nocast"),
    (131, 0x7A, "Of the Temple of Time's monsters, every one of its stats is near the top, and it has no weakness "
                "at all. Thieves and Dragon Knights, who raged through the other foes, struggle against its "
                "resistances. The Magic Knight's Darkness and the like deal damage fairly steadily. A member "
                "attacked twice in a row falls easily, so do not hold back with {Phoenix Tail}s, {Curada} and the "
                "like to heal. It may use its dreaded {Meteor} once its HP falls below 10%. If in doubt, check its "
                "remaining HP with {Libra} and finish it off at once.",
     "Here it casts no magic, {Meteor} included; Magic Knights have no Darkness here.", "noweak; nocast"),
    (132, 0x7B, "Its {Blizzaga} is strong, so it is a monster you will want to defeat first. Its HP is low, so a "
                "Thief or Dragon Knight striking first defeats it surely.", "Here it casts no magic.", "nocast"),
    (133, 0x7C, "A strong foe that acts twice a turn, has a high attack, and damages the whole party with Flame. "
                "With the Behemoth it has the strength of a boss, but it has a hole: thrusting is its weakness, so "
                "a dual-wielding Dragon Knight deals heavy damage. Heal the damage from Flame properly with {Cura} "
                "and the like.", "Weapon types do not matter here.", "casts:Flame"),
    (134, 0x88, "A monster of the Ancient Ruins. Unlike the other foes it does not divide and appears alone, but "
                "its HP and attack are high and it attacks twice: a strong foe. The Geomancer's Terrain helps "
                "too, but a Thief attacking with the Behemoth Knife and the {Air Knife} deals heavier damage and "
                "defeats it quickly. With a Black Wizard, {Blizzaga} works well too.",
     "There is no Behemoth Knife here.", "nocast"),
    (135, 0x89, "Its HP is high for the Ancient Ruins' dividing monsters, and one Terrain or Darkness may not "
                "defeat it. If you want to avoid the dividing, let a Geomancer or Black Wizard do the attacking, "
                "or finish it off at once with a dual-wielding Thief.",
     "It resists every element but dark, its weakness; Magic Knights have no Darkness here.",
     "weak:dark; resist:fire; nocast"),
    (136, 0x8A, "It uses level 3 black magic, but not with much power. It is a dividing monster, but attacking "
                "with a dual-wielding Thief defeats it easily.",
     "Here it casts no magic; it resists every element but dark, its weakness.", "nocast; weak:dark"),
    (137, 0x8B, "A monster that divides not only when attacked but by itself too, with Multiply. Once there are "
                "three they increase no further, so deal damage freely, Darkness and all.",
     "Magic Knights have no Darkness here.", "casts:Multiply; weak:dark"),
    (138, 0x8C, "One of the strong foes that come out of the chests in the undersea cave's hidden room. A monster "
                "that not only divides when attacked but also multiplies by itself with Multiply. To avoid the "
                "dividing you should attack with magic, but a monster made by dividing has the original's current "
                "HP, so if you have dealt solid damage, normal attacks defeat it too. Attacking with Darkness is "
                "good as well.", "Magic Knights have no Darkness here.", "casts:Multiply"),
    (139, 0x9F, "It comes out of the chest holding an {Elixir} in a hidden room of the Saronia underground maze. "
                "Its HP is somewhat high, but it is weak to lightning, so {Thundara} and the like defeat it without "
                "difficulty. The Kenkos you meet in normal encounters is the stronger foe. In normal encounters it "
                "appears only in Lake Dohr, so if you want to add to the number defeated, the time limit is your "
                "battle with Leviathan.", "Its attacks poison.", "weak:lightning; st:poison"),
    (140, 0xA0, "About one time in three it uses Glare and puts you to sleep. Its HP is not very high, so even "
                "without striking its weakness, a dual-wielding Thief's attack or the Magic Knight's Darkness "
                "defeats it. It appears only in Lake Dohr, so if you aim to complete the Bestiary, defeat it "
                "before you fight Leviathan.",
     "Magic Knights have no Darkness here.", "casts:Glare(sleep); weak:lightning"),
    (141, 0xA1, "It has no special attack, but three may appear at once, so you will want to sweep them away "
                "with Darkness, {Thundara} or the like. It appears only in Lake Dohr, so if you aim to complete "
                "the Bestiary, defeat it before you fight Leviathan.",
     "Magic Knights have no Darkness here.", "nocast; weak:lightning"),
    (142, 0xA2, "By the time you take on Lake Dohr, its {Blizzara} will hardly be a problem. Its HP is somewhat "
                "high, so one Darkness or {Thundara} may not defeat it. Combine several attacks on all the enemies "
                "to defeat it. It appears only in Lake Dohr, so if you aim to complete the Bestiary, defeat it "
                "before you fight Leviathan.",
     "Here it casts no magic; Magic Knights have no Darkness here.", "nocast; weak:lightning"),
    (143, 0xA3, "Its HP is on the low side for the foes of Bahamut's cave, but let your guard down and its "
                "Self-Destruct may deal heavy damage. Do not wear its HP down halfway; defeat it at once.", "",
     "casts:Self-Destruct"),
    (144, 0xA4, "A monster that readily appears three at once and is worth experience when defeated. Like "
                "Bahamut, wind is its weakness, so try out the strength of weapons such as the Dragon Lance. If you "
                "can deal 9999 or more damage to this monster, your chances of defeating Bahamut are good.",
     "Here it has no weakness, and there is no Dragon Lance.", "noweak; nocast"),
    (145, 0xA5, "Its attack magic is no problem at all before the battle with Bahamut, but its petrifying attack "
                "is a real nuisance. Strike their weakness all together with {Thundaga} and the like. If you fight "
                "mainly with single-target attacks, you will want to equip the {Reflect Mail}, {Rune Bracelet} and "
                "the like beforehand to guard against stone.",
     "Here it casts no magic and has no weakness, and its attacks poison rather than petrify.",
     "nocast; noweak; st:poison"),
    (146, 0xA6, "Easy to fight, with no special attack, and a monster that gives a lot of experience. It has no "
                "weakness, but a party that can stand up to Bahamut defeats it without trouble.", "",
     "nocast; noweak"),
    (147, 0xA7, "It often confuses with Glare, and even when it now and then attacks physically, that too may "
                "confuse. Its HP is more than twice the other foes', and a long battle with it is dangerous. Cut "
                "their number surely, one at a time. A confused member is cured safely with {Esuna}, or by another "
                "member taking off their equipment and punching them.",
     "Here its physical attacks put you to sleep instead.", "casts:Glare(confusion); st:sleep; hp>1200"),
    (148, 0x8E, "One of the strong foes that come out of the chests in the undersea cave's hidden room; even when "
                "it now and then appears in the Ancient Ruins it is plenty strong. It is undead, so never attack it "
                "with the {Blood Sword} or the like. A hard foe with very high HP, but {Raise} or a {Phoenix Tail} "
                "defeats it in one go. If you want to be sure, have everyone use them. Three White Wizards firing "
                "off {Curada} for heavy damage is another way.", "", "undead"),
    (149, 0x8F, "One of the strong foes that come out of the chests in the undersea cave's hidden room. Still, "
                "apart from a somewhat high attack it has no features, and its HP is not very high, so keep using "
                "the Magic Knight's Darkness and you defeat it early. When it appears in the Cave of Falgabard or "
                "the Cave of Darkness, it does not divide like the other monsters, so it is not hard to defeat.",
     "Magic Knights have no Darkness here.", "noweak; nocast"),
    (150, 0x90, "One of the kinds that do not divide in the Cave of Darkness. It uses attack magic, but that is "
                "not as strong as its physical attacks, so it is no problem. You can fight it well enough without "
                "a Magic Knight; mind only that its HP is somewhat high. Unlike the dividing monsters, defeating it "
                "gives decent experience.", "Here it casts no magic.", "nocast; noweak"),
    (151, 0x91, "A monster that divides, sword and all. It has no special attack, but to avoid the bother, fight "
                "with dark-element weapons. Its experience is low, so you can expect no reward for the work of "
                "defeating it.", "", "weak:dark; nocast"),
    (152, 0x92, "A monster that divides and has high HP besides. Deal damage with Terrain and the like so as not "
                "to make it divide. A Magic Knight equipped with the {Ashura} or {Kotetsu} defeats it easily.", "",
     "weak:dark; nocast"),
    (153, 0x93, "Its HP is on the low side next to the Balfrey it readily appears with, but it divides all the "
                "same. Until you get dark-element weapons, dealing damage with Terrain goes smoothly.", "",
     "weak:dark; hp<1620"),
    (154, 0x94, "It has the highest HP of the small fry in the Cave of Darkness, and it divides too: a nuisance. "
                "If you have a Magic Knight dual-wielding the {Kiku-ichimonji}, let them cut it down in an instant.",
     "Here its HP is below the other dividing foes'.", "weak:dark; hp<1000"),
    (155, 0x95, "One of the strong foes that come out of the chests in the undersea cave's hidden room. When it "
                "appears in Doga's cave too, take care: its HP is nearly twice the other monsters'. It acts twice "
                "a turn and its attack is high, so a member attacked twice in a row is in danger. A Dragon Knight "
                "with the {Wind Spear} and the Trident attacking with Jump strikes its weakness twice over and can "
                "deal 9999 damage, but may fall to its attacks first. As insurance, have four Dragon Knights all "
                "Jump, or ready two White Wizards to attack with {Aeroga}. In normal encounters it appears only in "
                "Doga's cave, so if you want to add to the number defeated, the time limit is your battle with "
                "Doga.",
     "Here its HP is about the other foes' and it has no weakness.", "noweak; nocast"),
    (156, 0x96, "A monster of physical attacks only, but its HP and attack are somewhat high, so do not let your "
                "guard down. Depending on the situation, Defend or Guard to block its attacks is one way. It "
                "appears only in Doga's cave, so if you aim to complete the Bestiary, defeat it before you fight "
                "Doga.", "", "nocast"),
    (157, 0x97, "A monster of physical attacks only. It has no outstanding ability, so if your Magic Knights and "
                "Thieves are well built up, you will not struggle. It appears only in Doga's cave, so if you aim to "
                "complete the Bestiary, defeat it before you fight Doga.", "", "nocast"),
    (158, 0x98, "Being confused makes the battle much worse. Striking its weakness with {Firaga} works, but to "
                "save MP for the boss, you will want to cut it down in an instant with a dual-wielding Thief's "
                "string of hits. It appears only in Doga's cave, so if you aim to complete the Bestiary, defeat it "
                "before you fight Doga.",
     "Here fire is not its weakness, and its attacks paralyse.",
     "noweak; st:paralysis; casts:Glare(confusion)"),
    (159, 0x99, "Beware: its attacks can petrify, which leads straight to a wiped-out party. Its HP is high too, "
                "so even a dual-wielding Thief rarely defeats it in one blow. If you are petrified, keep attacking "
                "while you cure it at once with a {Golden Needle}. It appears only in Doga's cave, so if you aim to "
                "complete the Bestiary, defeat it before you fight Doga.",
     "Here its attacks do not petrify.", "nost"),
    (160, 0x9A, "A monster that appears on the world map late in the game. Its HP and attack are low next to the "
                "other foes', but it readily appears three at once, so take care not to be overwhelmed by numbers. "
                "With a Summoner you may also sweep them away with {Catastrophe}.",
     "Its attacks poison.", "st:poison"),
    (161, 0x9B, "Its HP is a little high, but it has no special attack, and at the level for reaching the "
                "Labyrinth of the Ancients it is no particular danger. Use it to try out the jobs you got from the "
                "Earth Crystal.", "", "nocast"),
    (162, 0x9D, "A monster that appears on the late world map, and also in the basement of Cid's house once you "
                "advance the Mognet event. Take it lightly because it is alone, and its powerful Earthquake may "
                "deal heavy damage to the whole party. It acts twice a turn and its attack is high, so better to "
                "fight it as if it were a boss. If your healer keeps using {Curada} and the like, there is little "
                "danger of a wipe-out even after an Earthquake.",
     "There is no Mognet event here.", "casts:Earthquake"),
    (163, 0x9E, "Its HP and attack are somewhat high, but not much different from a Liger's: a monster of no "
                "particular danger. The area where it appears is a place you hardly need to walk, so check for it "
                "well if you want to complete the Bestiary.", "", "nocast"),
    (164, 0xA8, "It has no special attack at all: a weakling for a late-game foe. Still, its HP is nearly 6000, so "
                "if your levels are low you may struggle. Then it is better to raise your levels for a while near "
                "the Labyrinth of the Ancients.", "Here its HP is 920.", "nocast; hp<1000"),
    (165, 0xA9, "Its HP is far higher than the small fry before it, but strike its holy weakness and it falls "
                "fairly quickly. The {Holy Lance}, found deeper in the same dungeon, works well. The Iron Claws it "
                "summons are not very strong, so leave them for later.",
     "Here it has no weakness.", "noweak; casts:Summoning Magic"),
    (166, 0x17, "A monster with much the same nature as Unne. It is very dangerous to take a Snowstorm after "
                "{Tornado} has brought the whole party near death. Luckily it acts only once a turn, so you will "
                "rarely fall behind with healing. Concentrate your strongest attackers on it and you will want to "
                "defeat it in one or two turns.", "It also casts {Reflect}.",
     "casts:Tornado; casts:Snowstorm"),
    (167, 0xAA, "Like the Dullahan it holds its own head in one hand, yet for some reason it is not undead. Take "
                "care not to try to damage it with {Curaga} or the like by mistake. It acts twice a turn and may "
                "use {Breakga} whatever its remaining HP. Guard against stone with the {Reflect Mail}, {Rune "
                "Bracelet} and the like, or concentrate your attacks and defeat it early.", "",
     "noweak; casts:Breakga"),
    (168, 0xAB, "An undead monster, but using {Curaga} and the like to attack may leave you short for healing "
                "later. A Karateka attacking with both hands strikes its martial-arts and striking weaknesses for "
                "heavy damage. If you have it already, attacking with the {Holy Lance} is good too.",
     "Weapon types do not matter here.", "undead; nocast"),
    (169, 0xAC, "A monster that appears with a low chance in the Labyrinth of the Ancients. Its stats are beyond "
                "compare with normal small fry: stronger not only than that dungeon's boss but than the bosses of "
                "the Forbidden Land Eureka. If by bad luck you meet it before you reach the Crystal Tower, there is "
                "nothing for it but to steel yourself. If you do not mind the escape count, running with {Teleport} "
                "is the right answer. Its chance to use {Meteor} is about 10% at first, but once its HP is 9000 or "
                "less it always uses it. Work out the damage, and when you have worn its HP down to about 10000, "
                "concentrate your attacks and defeat it at once.",
     "Here its HP is 3000 and it casts no magic.", "nocast; hp<4000"),
    (170, 0xAF, "The attack magic it uses is no problem by the time you take on Eureka. It has no other notable "
                "means of attack or trait, so with the right level and equipment there is no reason to struggle.",
     "Here it casts no magic.", "nocast"),
    (171, 0xB0, "A monster that uses three kinds of ailment magic. A member turned into a toad by {Toad} is no use "
                "in battle, so be sure to have {Toad} or a {Maiden's Kiss} ready yourself.",
     "It also casts {Blizzara}.", "casts:Toad; casts:Blind; casts:Poison"),
    (172, 0xB1, "The Thunderbolt it now and then uses deals quite heavy damage to the whole party, so members with "
                "low magic defense beware. Do not use lightning attacks; defeat it as early as you can.",
     "It absorbs lightning.", "casts:Thunderbolt; absorb:lightning"),
    (173, 0xB2, "It appears alone, but it attacks twice, and it is dangerous when the same member is aimed at. "
                "Beware too of the {Quake} it uses once its HP is below 30%. A drawback is that it is the one small "
                "fry in Eureka the Geomancer's Black Hole does not work on. If in doubt, heal everyone each turn "
                "with {Curada} and the like. Reach the deepest part of Eureka and you can restore your MP too.",
     "Here it casts no magic.", "nocast"),
    (174, 0xB3, "A monster that appears alone, acts twice a turn, and may use Earthquake from the very start. You "
                "will want to concentrate your attacks and defeat it in one turn if you can; if that is hard, heal "
                "everyone with {Curada} and the like and fight so as not to take great harm. Even if you spend a "
                "lot of MP, you can restore it by reaching the deepest part of Eureka.",
     "Here it casts no magic.", "nocast"),
    (175, 0xB5, "An odd one out among the Medusas. It appears alone, but it acts twice a turn and its HP is on the "
                "high side. Dual-wielding the weapons you got in Eureka and concentrating your attacks goes "
                "smoothly.", "It casts {Drain}.", "casts:Drain; hp>4000"),
    (176, 0xB6, "Its HP is low and it is an easy foe, but beware: it may call a Kumkum with Summon. When a Kumkum "
                "appears, defeat it first.", "", "casts:Summoning Magic"),
    (177, 0xAD, "A monster with much the same nature as Doga. It no longer uses {Flare}, but instead its {Quake} "
                "on the whole party and petrifying {Breakga} are a nuisance. Its HP is on the high side, but "
                "dual-wield the weapons you got in Eureka and it does not take long to defeat.",
     "It also casts {Drain}.", "casts:Quake; casts:Breakga"),
    (178, 0xB7, "It uses Flame rarely; its main attack is two physical blows in a row. Its attack is on the high "
                "side, so take care when Thieves or Karateka are in the front row. Even without striking its ice "
                "weakness with {Blizzaga} and the like, the weapons you got in Eureka defeat it without trouble.",
     "Here it breathes Flame on nine turns in ten; it absorbs fire.", "casts:Flame; weak:ice; absorb:fire"),
    (179, 0xB8, "It seems to be a monster in platinum armour, but its defense is not especially high. Once its HP "
                "is below half, it aims to petrify with {Breakga}. Even if one member is petrified, if it looks as "
                "though one more turn will defeat it, you may keep attacking. With the {Ribbon}, {Rune Bracelet}, "
                "{Reflect Mail} and the like equipped you can fight safely.",
     "Here it may cast {Breakga} at any HP.", "casts:Breakga"),
    (180, 0xB9, "Besides its normal appearances, it may also appear through a Burak's Summon. Usually it deals "
                "damage with attack magic, but once its HP is below 60% it may use {Death}. Every weapon element "
                "but martial arts deals double damage, so defeat it swiftly with physical attacks.",
     "Here it may cast {Death} at any HP, and its attacks petrify slowly; "
     "weapon types do not matter.", "casts:Death; casts:Firaga; st:gradual-stone"),
    (181, 0xBA, "A foe of the Crystal Tower, but behind the falls of Falgabard you fight one in an event. At that "
                "point its attack is high, so even though it is alone, do not let your guard down. With Darkness "
                "you can attack without trouble even when blinded. Just in case, let your White Wizard keep using "
                "{Cura} on everyone.",
     "Magic Knights have no Darkness here.", "nocast"),
    (182, 0xBB, "A foe that no ailment but poison affects. It uses {Protes}, but with little effect, so keep "
                "attacking regardless. Its blinding and poisoning trigger rarely, and it does not act twice a "
                "turn, so in the World of Darkness it is fairly easy to defeat.",
     "Here its attacks carry no ailment.", "casts:Protes; nost"),
    (183, 0xBC, "It has more HP than the Chief, and it never wastes a turn: it always attacks physically. Its "
                "blinding and poisoning trigger often too, so you cannot relax. No ailment but poison affects it, "
                "so you too should use your heaviest attacks and defeat it early. With the {Ribbon} equipped you "
                "are safe from blindness and poison.",
     "Here its attacks carry no ailment, and it casts {Blind} now and then.",
     "nost; casts:Blind; hp>2110"),
    (184, 0xBD, "A monster that attacks twice with a higher attack than General, Eureka's boss. It uses no magic, "
                "but for that very reason it always attacks physically, so take care when members with low "
                "defense are in the front row. If you see no chance to defeat it within two turns, it is safer for "
                "your healer to devote themselves to healing everyone with {Curada} and the like.", "", "nocast"),
    (185, 0xC8, "One of the three dragons. It is a step below the other two, yet it boasts extraordinary HP and "
                "stats: a strong foe far beyond Xande. It appears, though with a low chance, on 5F of the Crystal "
                "Tower, a long way from the stairs, so take care on your way to defeat Xande. If you sense danger, "
                "better to run with {Teleport}. If you fight, its physical attacks can silence, so your healer "
                "must have a {Ribbon} or the like. If you can defeat this dragon with room to spare, Xande of "
                "course, and the four bosses of the World of Darkness and the final boss too, should be no problem. "
                "When defeated it drops, with a low chance, one of the Onion equipment (the Onion Sword, Onion Helm "
                "or Onion Shield). The Onion Helm is this dragon's own item. If it does not drop an Onion item, it "
                "always drops an {Elixir}.",
     "Here its attacks do not silence, and its Onion items are the {Onionlet}, {Onion Armor}, {Onion Helm} "
     "and {Onion Sword}.",
     "nost; drop:Onionlet; drop:Onion Armor; drop:Onion Helm; drop:Onion Sword; drop:Elixir"),
    (186, 0xAE, "One of the three dragons, with stats stronger than the Yellow Dragon's and weaker than the Red "
                "Dragon's. It is small fry that appears with a low chance on 6F of the Crystal Tower (the floor "
                "with the passage surrounded by water), but at a level that can only just defeat Xande you have "
                "little hope of winning. If by bad luck you meet it, run with {Teleport}. Its physical attacks can "
                "confuse, so if you fight, everyone needs a {Ribbon}. When defeated it drops, with a low chance, "
                "one of the Onion equipment (the Onion Sword, Onionlet or Onion Shield). The Onionlet is this "
                "dragon's own item. If it does not drop an Onion item, it always drops an {Elixir}.",
     "Here its attacks do not confuse, and its Onion items are the {Onion Shield}, {Onion Helm}, {Onion "
     "Armor} and {Onion Sword}.",
     "nost; drop:Onion Shield; drop:Onion Helm; drop:Onion Armor; drop:Onion Sword; drop:Elixir"),
    (187, 0xDF, "The dragon with the highest stats of the three. The strongest small fry, appearing with a low "
                "chance on 7F of the Crystal Tower (the floor with the long staircase). A hard foe equal to or "
                "beyond the bosses of the World of Darkness, so meeting it is a crisis. Rather than fight it "
                "carelessly, you should run with {Teleport}. Its only added effect is poison, but it takes long to "
                "defeat, so losing HP little by little is dangerous. If you fight, everyone should equip a "
                "{Ribbon}. When defeated it drops, with a low chance, one of the Onion equipment (the Onion Sword, "
                "Onion Armor or Onion Shield). The Onion Armor is this dragon's own item. If it does not drop an "
                "Onion item, it always drops an {Elixir}.",
     "Here its attacks do not poison, and its Onion items are the {Onion Sword} and {Onion Shield}.",
     "nost; drop:Onion Sword; drop:Onion Shield; drop:Elixir; hp>10000"),
    (188, 0xC0, "An odd one out among the Guardians, and like them it uses physical attacks that can confuse. With "
                "no other means of attack, the chance of being confused is high: a dangerous monster. It has no "
                "weakness, so again making good use of the Eureka weapons and attacking physically yourself is "
                "best. Members wearing the {Ribbon} can fight without being confused.",
     "Here its attacks do not confuse.", "nost; noweak; nocast"),
    (189, 0xC1, "The small fry of the World of Darkness with the highest attack, and it acts twice a turn. It is "
                "dangerous when the same member is attacked in a row, or attacked after heavy damage from "
                "Earthquake. Fight while you heal everyone with {Curada} and the like.",
     "Here it casts {Protes}, not Earthquake.", "casts:Protes"),
    (190, 0xC2, "Its Thunderbolt on the whole party has little power, nothing to fear for a party that has "
                "reached the Crystal Tower or the World of Darkness. Mind only its paralysing attacks and it is a "
                "foe you defeat without any particular trouble.",
     "Here its attacks do not paralyse.", "casts:Thunderbolt; nost"),
    (192, 0xC4, "A monster that appears only on the floor just before the final boss. It raises its agility with "
                "{Haste}, but fight on regardless. Still, it acts twice a turn, so heal early. Its silencing "
                "triggers often, but with everyone wearing a {Ribbon} there is no problem.",
     "Here its attacks do not silence.", "casts:Haste; nost"),
    (193, 0xC5, "Its name sounds like a higher version of Scylla, Eureka's boss, but it uses neither {Holy} nor "
                "{Flare}, so it is less dangerous. Block its petrification with a {Ribbon} and you can win by force "
                "from there.", "Here its attacks do not petrify.", "nocast; nost"),
    (194, 0xC6, "Like Cerberus, a monster that attacks three times. It does not have a boss's attack, of course, "
                "and its Thunderbolt is not that strong either, but if the same member is attacked in a row they "
                "may fall. Just in case, it is safer to keep healing everyone with {Curada} and the like. Its HP is "
                "low for a monster that appears alone, so with enough attack you can defeat it in one turn.",
     "Here it casts {Drain}, not Thunderbolt, and its attacks confuse.", "casts:Drain; st:confusion"),
    (195, 0xC7, "A monster that appears only on the floor just before the final boss. Its silencing is no problem "
                "if everyone wears a {Ribbon}, but its attack is on the high side, so heal early. It appears "
                "alone, but its HP is on the high side, so prepare for a long battle.",
     "Here its attacks do not silence.", "nost; nocast"),
]
