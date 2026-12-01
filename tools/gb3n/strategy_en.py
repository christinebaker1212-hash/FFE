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
     "Luneth is the remake's hero; here, read it as your first member.", "hp<10; nocast"),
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
     "Weapon-type weaknesses and Bronze Knuckles are the remake's; here it casts {Blind}.",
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
     "Weapon-type weaknesses are the remake's, and here it casts no magic.", "nocast"),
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
     "Weapon-type weaknesses are the remake's.", "weak:lightning"),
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
     "Weapon-type weaknesses and resistances are the remake's; here it has no elemental weakness.",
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
     "Here its attacks do not silence, and weapon-type weaknesses are the remake's; it casts {Fire}, "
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
     "Here it may self-destruct on any turn, half the time, whatever its HP. Its weakness is fire, not ice.",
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
     "Here its only weakness is lightning (Light Arrows are the remake's; {Thunder Arrows} strike it).",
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
     "Here its weakness is fire, not ice: use a {Burning Staff}. Weapon-type resistances are the remake's.",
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
               "Darkness is safe.", "Darkness is the remake's Magic Knight command.", "noweak; nocast"),
    (83, 0x53, "Its Glare, which confuses, is more of a threat than its paralysing physical attack. It uses Glare "
               "with a fairly high chance, so it is dangerous unless you defeat it early with {Thundara} or the "
               "like. If your main fighter is confused, a member with low attack taking off their weapon and "
               "punching them gets them back on their feet a little more safely.", "",
     "st:paralysis; casts:Glare(confusion); weak:lightning"),
    (84, 0x54, "A monster that breathes Stinking Breath to inflict all sorts of ailments on one member. Like all "
               "slimes, martial-arts and striking attacks hardly work, so a Monk or Viking is at a disadvantage, "
               "and so is a Thief with a {Boomerang} equipped. A Knight's or Magic Knight's weapon, or {Fira}, "
               "deals heavy damage.",
     "Here wind is its weakness and weapon-type resistances are the remake's; its Stinking Breath "
     "paralyses.", "casts:Stinking Breath; weak:wind"),
    (85, 0x55, "An animal monster that hops about. It uses {Blind} fairly often to blind you. If using {Eye "
               "Drops} and the like after the battle is a chore, defeat it early, with a high-HP Magic Knight "
               "using Darkness or the like.",
     "Here it casts {Blind} only now and then; Darkness is the remake's.", "casts:Blind"),
    (86, 0x56, "An odd one out among the salamanders: it too breathes Fire Breath for heavy damage to the whole "
               "party. Members with low magic defense must take special care. It acts twice a turn and its HP "
               "and attack are very high: strong enough to appear boldly on its own. It is weak to ice, so now is "
               "the time to use {Blizzaga}.",
     "Here it casts {Fira}, {Blizzara} and {Thundara}, and absorbs fire.",
     "weak:ice; absorb:fire; casts:Fira; casts:Blizzara; casts:Thundara"),
    (87, 0x57, "A troublesome monster that puts you to sleep with physical attacks. Before you are put to sleep, "
               "strike its ice weakness with {Blizzara} or the like, or defeat it with the Magic Knight's "
               "Darkness or the like.",
     "Here it has no weakness, and Darkness is the remake's.", "st:sleep; noweak"),
    (88, 0x58, "It attacks with level 3 black magic. Volleys of magic in a back attack are very dangerous, so keep "
               "your HP well up where it appears. Every attack element but martial arts is a weakness, so "
               "attacking with a high-attack job defeats it easily.",
     "Weapon-type weaknesses are the remake's.", "casts:Fira; casts:Blizzara; casts:Thundara"),
    (89, 0x59, "A monster that appears only on 2F of Goldor's manor (the floor with the chests). Confusion from its "
               "physical attack and its {Toad} are a real nuisance, and its {Blizzara} is dangerous too. When it "
               "appears, defeat it early with Darkness or the like.",
     "Here its attacks do not confuse; Darkness is the remake's.", "nost; casts:Toad; casts:Blizzara"),
    (90, 0x5A, "It has no special attack and two elemental weaknesses, so it is a fairly easy, safe monster to "
               "defeat. The Thunder Spear strikes both weaknesses for four times the damage, but Darkness or "
               "Terrain defeat it well enough.",
     "Here it has no weakness and resists lightning, so leave the Thunder Spear; Darkness is the remake's.",
     "nocast; noweak; resist:lightning"),
    (91, 0x5B, "Its {Thunder} is little problem, but its physical attack is strong, and a critical hit deals "
               "heavy damage. The Geomancer, with low defense, must take special care. Its HP is high too: a foe "
               "you will want to defeat early with Darkness again and again.",
     "Darkness is the remake's.", "casts:Thunder; resist:lightning"),
    (92, 0x5C, "A mysterious bear said to have a golden body. Its attack is the highest of the small fry in "
               "Goldor's manor, so a Geomancer and the like take heavy damage even in the back row. Again you "
               "will want to clear it away early with Darkness or the like.",
     "Here it also casts {Break}; Darkness is the remake's.", "casts:Break"),
    (93, 0x5D, "It is clad in armour, but its defense is not especially high, and the {Thunder} it uses is not "
               "very strong. Deal damage with Darkness or Terrain.",
     "Here it casts no magic; Darkness is the remake's.", "nocast"),
    (94, 0x5E, "Quick on its feet, it often strikes first, putting you to sleep with physical attacks and "
               "confusing you with Glare. Both ailments are cured by physical attacks, so it is safe to take off "
               "your weapon and attack the sleeping or confused ally.",
     "Here its attacks confuse rather than put you to sleep.", "st:confusion; casts:Glare(confusion)"),
    (95, 0x5F, "A beast, yet a clever monster that uses much magic. Volleys of level 3 attack magic are "
               "especially dangerous, so you should defeat it early. Every weapon element but martial arts is a "
               "weakness, so attacking with swords, spears and the like deals heavy damage.",
     "Weapon-type weaknesses are the remake's; it also casts {Break} and {Shade}.",
     "casts:Fira; casts:Break; casts:Shade"),
]
