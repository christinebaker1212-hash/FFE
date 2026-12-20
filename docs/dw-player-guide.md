# Digimon World (English patch): raising and evolution guide

How your partner decides what to evolve into, taken from the game's own code and data
(the tables below are generated from the English build by `tools/dw/evoguide.py`). If you
keep ending up with Numemon, read "Growth to Mature" first.

## Stages and timing

| Stage | Next check | What happens |
|---|---|---|
| Infant I | after 6 hours | always evolves |
| Infant II | after 24 hours | always evolves; its highest stat picks the Growth form |
| Growth (Rookie) | every hour from 72 hours | evolves as soon as a Mature form qualifies; **at 96 hours with nothing qualified it becomes Numemon** |
| Mature (Champion) | every hour from 144 hours | evolves as soon as a Perfect form qualifies; otherwise it simply stays |
| Perfect (Ultimate) | - | the last stage |

Hours are in-game hours since the last evolution (an in-game day is 24 of them; the clock
runs fast). Evolving resets care mistakes and the battle count to 0 and sets weight to the
new form's base weight, so every check counts only what happened during the current stage.

## The four conditions (Growth to Mature, Mature to Perfect)

Every form your partner can become (its row in the tables) is scored on four conditions:

1. **Stats**: every stat listed is at or above the number shown (all of them, or no point).
2. **Care mistakes**: "at most N" or "N or more", as listed. Some forms want a sloppy Tamer.
3. **Weight**: within 5 of the form's ideal weight (the range shown).
4. **Bonus**: any **one** of the listed extras: Discipline, Happiness, a number of battles
   (some want *few* battles), a number of moves learned, or evolving from one particular
   Digimon.

A form qualifies with **3 of the 4**. If several qualify at once, the game picks the one
whose required stats your partner is best at (the average of those stats; HP and MP count
a tenth), and it prefers a form you have never raised before over one already in your
Digimon Chart.

### Avoiding Numemon

- Check where your Growth Digimon is heading by about the third day (72 hours). From then
  on every hour is a chance to evolve, and the 96-hour mark is the deadline.
- Weight is often the easiest point: food adds weight, training takes it off.
- Stats need **all** listed stats over the line. Train the lowest one.
- Care mistakes: ignoring its calls (hunger, sleep, the toilet) counts against you. Forms
  like Greymon or Angemon allow almost none; Meramon or Ogremon want some.
- The bonus is usually the cheapest: scold it when it misbehaves for Discipline, keep it
  happy, learn moves, or fight (or avoid) battles as listed.
- Talk to Jijimon and choose "Advice": he looks at your partner, names the form it is
  closest to, grades its progress (D to A), says which stats are coming along and which are
  short, and hints at weight, care, discipline, happiness, battles and moves. When a Growth
  Digimon is over two days old and nothing is in reach yet, he warns you how much time is
  left. ("Town Status" gives his usual Prosperity report.)

## Infant II to Growth

At this stage the partner's **highest** stat decides (HP and MP count a tenth): each
Infant II has two Growth forms, and between them they cover all six stats.

| Infant II | Becomes | if its highest stat is |
|---|---|---|
| Koromon | Agumon | HP or MP or Offense |
| Koromon | Gabumon | Defense or Speed or Brains |
| Tsunomon | Elecmon | HP or Offense or Speed |
| Tsunomon | Penmon | MP or Defense or Brains |
| Tokomon | Patamon | HP or Offense or Brains |
| Tokomon | Piyomon | MP or Defense or Speed |
| Tanemon | Palmon | MP or Speed or Brains |
| Tanemon | Betamon | HP or MP or Defense |

## Growth to Mature

| Becomes | From | Stats (all of these) | Care mistakes | Weight | Bonus (any one) |
|---|---|---|---|---|---|
| Greymon | Agumon | Offense 100, Defense 100, Speed 100, Brains 100 | at most 1 | 25-35 | Discipline 90+ / 35+ moves |
| Airdramon | Piyomon | MP 1000, Speed 100, Brains 100 | at most 1 | 25-35 | Discipline 90+ / 35+ moves |
| Tyrannomon | Agumon, Gabumon, Patamon | HP 1000, Defense 100 | at most 5 | 25-35 | at most 5 battles / 28+ moves |
| Meramon | Agumon | Offense 100 | 5 or more | 15-25 | 10+ battles / 28+ moves |
| Seadramon | Betamon | HP 1000, MP 1000 | 3 or more | 25-35 | at most 5 battles / 28+ moves |
| Kabuterimon | Kunemon, Piyomon | HP 1000, MP 1000, Offense 100, Speed 100 | at most 1 | 25-35 | from Kunemon / 35+ moves |
| Angemon | Elecmon, Patamon | MP 1000, Brains 100 | at most 0 | 15-25 | from Patamon / 35+ moves |
| Birdramon | Agumon, Piyomon | Speed 100 | 3 or more | 15-25 | from Piyomon / 35+ moves |
| Garurumon | Gabumon, Penmon | MP 1000, Speed 100 | at most 1 | 25-35 | Discipline 90+ / 28+ moves |
| Yukidarumon | Penmon | MP 1000, Brains 100 | at most 5 | 25-35 | Happiness 50+ / 28+ moves |
| Whamon | Betamon, Palmon, Penmon | HP 1000, Brains 100 | at most 5 | 35-45 | Discipline 60+ / 28+ moves |
| Vegiemon | Kunemon, Palmon | MP 1000 | 5 or more | 5-15 | Happiness 50+ / 21+ moves |
| Unimon | Patamon, Piyomon | HP 1000, Speed 100 | at most 3 | 25-35 | 10+ battles / 35+ moves |
| Ogremon | Gabumon, Patamon | HP 1000, Offense 100 | 5 or more | 25-35 | 15+ battles / 35+ moves |
| Shellmon | Betamon, Penmon | HP 1000, Defense 100 | 5 or more | 35-45 | from Betamon / 35+ moves |
| Centarumon | Agumon, Gabumon | Brains 100 | at most 3 | 25-35 | Discipline 60+ / 28+ moves |
| Bakemon | Elecmon, Kunemon | MP 1000 | 3 or more | 15-25 | Happiness 50+ / 28+ moves |
| Drimogemon | Gabumon, Patamon | Offense 100 | 3 or more | 35-45 | Happiness 50+ / 28+ moves |
| Monochromon | Agumon, Gabumon | HP 1000, Defense 100, Brains 100 | at most 3 | 35-45 | at most 5 battles / 35+ moves |
| Leomon | Elecmon, Patamon | Offense 100, Speed 100, Brains 100 | at most 1 | 15-25 | 10+ battles / 35+ moves |
| Coelamon | Betamon, Palmon | Defense 100 | 3 or more | 25-35 | at most 5 battles / 35+ moves |
| Cockatrimon | Elecmon, Piyomon | HP 1000 | 3 or more | 25-35 | from Piyomon / 28+ moves |
| Kuwagamon | Kunemon, Palmon | HP 1000, MP 1000, Offense 100, Speed 100 | 5 or more | 25-35 | from Kunemon / 28+ moves |
| Mojyamon | Penmon | HP 1000 | 5 or more | 15-25 | at most 5 battles / 28+ moves |
| Igamon | Palmon | MP 1000, Offense 100, Speed 100 | at most 1 | 5-15 | 15+ battles / 35+ moves |

## Mature to Perfect

| Becomes | From | Stats (all of these) | Care mistakes | Weight | Bonus (any one) |
|---|---|---|---|---|---|
| MetalGreymon | Greymon, Tyrannomon, Meramon, Drimogemon, Monochromon | HP 4000, MP 3000, Offense 500, Defense 500, Speed 300, Brains 300 | at most 10 | 60-70 | Discipline 95+ / 30+ battles / 30+ moves |
| Mamemon | Yukidarumon, Whamon, Leomon, Mojyamon, Igamon, Panjyamon | Offense 400, Defense 300, Speed 300, Brains 400 | 15 or more | 0-10 | Happiness 90+ / 25+ moves |
| Monzaemon | Numemon | HP 3000, MP 3000, Offense 300, Defense 300, Speed 300, Brains 300 | at most 0 | 35-45 | 50+ battles / 49+ moves |
| SkullGreymon | Greymon, Devimon, Garurumon, Bakemon, Mojyamon | HP 4000, MP 6000, Offense 400, Defense 400, Speed 200, Brains 500 | 10 or more | 25-35 | 40+ battles / 45+ moves |
| MetalMamemon | Kabuterimon, Yukidarumon, Monochromon, Igamon | Offense 500, Defense 400, Speed 400, Brains 400 | at most 15 | 5-15 | Happiness 95+ / 30+ moves |
| Andromon | Meramon, Angemon, Ogremon, Centarumon, Leomon, Panjyamon | HP 2000, MP 4000, Offense 200, Defense 400, Speed 200, Brains 400 | at most 5 | 35-45 | Discipline 95+ / 30+ battles / 30+ moves |
| Giromon | Unimon, Ogremon, Centarumon, Bakemon | Offense 400, Speed 300, Brains 400 | 15 or more | 0-10 | Happiness 95+ / 100+ battles / 35+ moves |
| Etemon | Sukamon | HP 2000, MP 3000, Offense 400, Defense 200, Speed 400, Brains 300 | at most 0 | 10-20 | 50+ battles / 49+ moves |
| Megadramon | Devimon, Airdramon, Tyrannomon, Seadramon | HP 3000, MP 5000, Offense 500, Defense 300, Speed 400, Brains 400 | at most 10 | 50-60 | 30+ battles / 30+ moves |
| Piccolomon | Vegiemon, Cockatrimon, Kuwagamon, Igamon | Offense 300, Defense 300, Speed 400, Brains 400 | 15 or more | 0-10 | Happiness 95+ / 25+ moves |
| Digitamamon | Nanimon | HP 3000, MP 3000, Offense 400, Defense 400, Speed 400, Brains 300 | at most 0 | 5-15 | 100+ battles / 49+ moves |
| Hououmon | Airdramon, Angemon, Birdramon, Unimon, Cockatrimon | HP 4000, MP 4000, Speed 400, Brains 600 | at most 3 | 25-35 | Discipline 100+ / at most 0 battles / 40+ moves |
| HerculesKabuterimon | Kabuterimon, Shellmon, Kuwagamon | HP 7000, Offense 400, Defense 600, Speed 400 | at most 5 | 50-60 | at most 0 battles / 40+ moves |
| MegaSeadramon | Seadramon, Garurumon, Whamon, Shellmon, Coelamon | MP 4000, Offense 500, Defense 400, Brains 400 | at most 5 | 25-35 | at most 0 battles / 40+ moves |

HP and MP are shown at their full values (the game compares a tenth of each).

## Special forms

These are not in the tables; they come from events rather than the four conditions.

| Digimon | How |
|---|---|
| Numemon | a Growth Digimon that reaches 96 hours with no Mature form qualified |
| Sukamon | 16 poops left on the ground instead of in a toilet |
| Monzaemon, Etemon, Digitamamon | the Perfect forms of Numemon, Sukamon and Nanimon (see the table) |
| Devimon, Nanimon, Vademon, Kunemon | special events in the story or in battle |
| Panjyamon | give a Growth Digimon the Noble Mane (Freezeland) |
| Gigadramon | give a Mature Digimon the Giga Hand (Dino Region) |
| MetalEtemon | give a Mature Digimon the Metal Banana (Tropica Jungle) |
| Any form with its own item (Gray Claw for Greymon, and so on) | use the item on the stage before; no stat bonus, and happiness drops |
