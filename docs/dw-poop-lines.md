# Poop remarks (approved)

Each recurring character says their line once: the first time you talk to them while one of
your partner's poops lies within 2.5 tiles of them (of you, at a shop counter, since the
shopkeeper stands about four tiles behind it). The line comes first, then their usual
conversation. Punimon (the rest-bed attendant in Jijimon's house) also says its line on its
own when the partner relieves itself in front of it after resting. Scope: File City (plaza,
upper town, every building), the Gear Savanna card market and the Green Gym. One script flag
per character (720 + its index in `tools/dw/poop.py`); `{partner}` is the partner's name.
Implementation: `tools/dw/poop.py`; engine notes in `docs/dw-engine-notes.md`.

## Jijimon's house

- **Jijimon** (117): "Hm? What's that...? Ah! Good grief! Not on my floor!"
- **Tokomon** (30): "Ah! Something smells funny... Ah, um... I'll go get a broom!"
- **Botamon** (1): "Pee-yew, shu! That's stinky, shu!"
- **Punimon** (15): "U-um...that kind of stinks, you know..."
- **Angemon** (142): "Even the holiest light cannot purify... that."
- **Monzaemon** (138): "Oh my, oh my! That's not very lovely at all!"
- **Airdramon** (131): "...I have guarded this town through many storms. This is insulting."

## Town plaza

- **Yuramon** (43): "Fresh rumor, desu! Someone left a stinky present right here, desu!"
- **Sukamon** (159): "Ooh! Now that's a fine-looking one, it is! You've got real talent, you do!"
- **Andromon** (160): "Warning. Foreign object detected. Olfactory receptors deactivated."
- **Cockatrimon** (168): "Wh-what is THAT next to my masterpiece?! Is this some kind of statement?!"
- **Greymon** (129): "Hmph! I've faced a hundred foes, but that thing is the toughest yet!"
- **Greymon (Arena)** (178): "Hmph! I've faced a hundred foes, but that thing is the toughest yet!"
- **Tanemon** (44): "Oh, um... If that's fertilizer for the Meat Farm, thank you... I think?"
- **Palmon** (164): "Ugh! I was trying to photosynthesize! Now all I can smell is THAT!"
- **Vegiemon** (147): "Heh, the crops might like it, but I sure don't!"
- **Whamon** (146): "Hahaha! I've smelled many things at sea, but that beats them all!"

## Upper town

- **Bakemon** (157): "Bake?! Ba-BAKE! Baaaake!!"
- **Shellmon** (155): "Extra, extra! Stinky scandal in town! ...Hmm, maybe that's not front-page news."
- **Betamon** (128): "Teheehee... Um, that isn't something I can sell in my shop, you know?"
- **Kunemon** (152): "Mmm, I'll eat most things that grow around here, but I'm not touching that."
- **Tsunomon** (16): "Hey! We just fixed this town up! Don't go messing it up like that!"
- **Elecmon** (140): "Let's build a bright town... not a smelly one!"
- **Megadramon** (172): "I am the strongest... but even I cannot stand that stench..."
- **Ogremon** (154): "Oi! Somebody's been makin' a mess! ...What? Don't look at ME!"

## Storage

- **Agumon** (3): "Whoa! I hold on to items for free, but I'm NOT holding on to that!"
- **Poyomon** (29): "Is that... something Digimon do after they evolve? I'll ask Grandpa..."
- **Nanimon** (171): "Hey, hey! Watch where yer Digimon goes! Have some manners!"

## Clinic

- **Centarumon** (156): "Hm. A healthy Digimon makes healthy droppings..."
- **Coelamon** (167): "Well now, I suppose that stool is in good enough shape..."

## Restaurant (chef varies, plus the jukebox)

- **Meramon** (133): "Don't think that'll smell good if I burn it, heh heh..."
- **Tyrannomon** (132): "Hahaha! Hey, hey! Not in my restaurant! You'll ruin everyone's appetite!"
- **Garurumon** (144): "...I may have hidden talents, but I'm not touching that."
- **Yukidarumon** (145): "Yo! That's no way to treat a restaurant! Want me to freeze it?"
- **Vademon** (150): "......Earthling custom? ...Oh-kay."
- **Digitamamon** (174): "Hmph. In my restaurant, the only thing a Digimon should leave behind is a compliment."
- **Giromon** (161): "Gigigi! Gihihi! Now THAT'S explosive!!"

## Item shop

- **Patamon** (151): "Heyyy, I can't sell this! Nobody's gonna buy it! ...Right?"
- **Piyomon** (163): "Eek! Something stinky is right by the counter, piyo!"
- **Unimon** (153): "If I may be so bold... that is most unbecoming of a fine establishment."
- **Monochromon** (165): "Grr... My nose is far too good for this job right now."
- **Piccolomon** (173): "Ohh, senor! You leavin' me a gift?"

## Special shop

- **Numemon** (135): "Hekoheko... Now that's a nice one. Kinda makes me wanna throw it, heko."
- **Mojyamon** (170): "Ohh, now I done seen a lot of things, but that ain't somethin' I'd sell."
- **Mamemon** (137): "Ohhh, don't leave that heeere! Even my super useful items can't fix that!"
- **Devimon** (130): "Kukuku... Defiling my shop? Even I wouldn't stoop so low."
- **Igamon** (175): "That isn't one of the 128 kinds of items, chi. Please don't leave it here, chi."

## Transport, Arena, Treasure hunt

- **Birdramon** (143): "I'll carry anything... anything except that. Heh heh..."
- **Leomon** (166): "A true warrior cleans up after himself. ...And after his partner."
- **MetalGreymon** (179): "Heh heh... A new title for you: '{partner} the Pooper'! ...Just kidding."
- **Drimogemon** (158): "Yo! I dig up treasure, ya know, but that ain't treasure!"
- **Gabumon** (139): "Um...I kind of wish I hadn't found that."

## Ice room, Card shop, Green Gym

- **Penmon** (176): "Whoa! Slippery AND smelly!"
- **MetalMamemon** (149): "Analysis complete: disgusting. Remove it."
- **Market Shopkeeper** (118): "Oh dear, oh dear... that is not merchandise, aru."
- **Koromon** (2): "Training is important, but so is cleaning up after yourself!"
- **Kabuterimon** (141): "Bzzt! Even bugs have their limits!"
- **Kuwagamon** (169): "Grr... My pincers aren't for picking THAT up!"

## Judgment calls

- The two Greymon (129 in the plaza, 178 in the Arena) are different characters with the same
  line and separate flags.
- Sukamon and Numemon, who love filth, admire it instead of complaining.
- Verbal tics follow each character's own lines: Yuramon's "desu", Botamon's "shu", Piyomon's
  "piyo", Igamon's "chi", the card market keeper's "aru".
- Left out: the Arena reception desk and signboards (not characters), the Green Gym slot
  machines, and characters who can leave for good (story-only Gekomon, Tin Dolls, field shops).
