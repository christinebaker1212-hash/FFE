# Glossary: Kakuge Yarou - Fighting Game Creator

Japanese personal names keep the game's family-name-first order.

## Characters

| Japanese | English | Notes |
|---|---|---|
| Ｌ・ＢＩＳＳ / エルビス | L-BISS | Gondo's robot. The name is written in Latin letters and read エルビス ("Elvis") in dialogue; the dialogue uses the written name for consistency. |
| バッテリー・工藤 | Battery Kudo | pro wrestler; ring name バッテリー = "Battery". |
| 奥田 圭 / ケイ | Okuda Kei / Kei | |
| 鴫原 愛 / あい | Shigihara Ai / Ai | |
| シア・チェン / シア | Shia Chen / Shia | alternative romanization "Xia"; kept as the katakana reads. |
| カイ・ミトニック / カイ | Kai Mitnick / Kai | |
| 矢都築 轍 / テツ | Yatsuzuki Tetsu / Tetsu | reading of 矢都築 is inferred (ya-tsu-zuki); 轍 is confirmed as テツ by the dialogue. |
| 権堂 | Gondo | L-BISS's owner. |
| でじこ | Dejiko | background guest character. |

## Game terms

| Japanese | English | Notes |
|---|---|---|
| 格ゲー野郎 | Kakuge Yarou | title, kept as the proper name of the game. |
| 野郎技 / 超野郎技 | Yarou Move / Super Yarou Move | the game's special/super move coinage (野郎 = "guy"), kept visible. |
| 極烈流 | Kyokuretsu-style | Tetsu's karate school, a proper name. |
| 気功 | Qigong | ki projectile. |
| 気合弾 / 気合だま | Spirit Shot / Spirit Ball | 弾 in kanji vs. だま in kana (Ai's childlike names). |
| 気合 | Spirit | |
| 乱舞 | Frenzy | |
| 崩拳 | Crumbling Fist | |
| 発ケイ | Hakkei | the martial-arts term (発勁). |
| 延髄斬り | Enzuigiri | the standard wrestling term. |
| 当て身 | Counter | the fighting-game sense: catch the attack and counter. |
| 首刈り | Neck-Reaper | |
| 番長 | Gang Boss | delinquent boss. |
| ＳＪ | SJ | kept as written. |
| Ｃ / Ｂ / Ａ suffixes | C / B / A | strength variants, kept. |
| 下段 / 中段 / 上段 | Low / Mid / High | Tetsu has 下段蹴り, 下段キック and ローキック: Low-Level Kick, Lower Kick, Low Kick (and 中段蹴り / 中段キック: Mid-Level Kick, Middle Kick), so that each stays distinct. |

## System words

| Japanese | English | Notes |
|---|---|---|
| あり / なし | Yes / None | on/off style options. |
| 極悪 / 最強 / 強い / 普通 / 微弱 / 弱い / 最弱 | Vicious / Strongest / Strong / Normal / Feeble / Weak / Weakest | CPU strength. |
| 白紙 | Blank | blank sheet. |
| モブ | Mob | background crowd characters. |
| オス！ | Osu! | karate greeting. |

## Formatting

- A run of full-width spaces in the middle of a help line pads the text to the next
  line of the box. It becomes `\n`; the wrap patch at `0x800479D0` will honour it.
- Leading full-width spaces (menu indents) become the same number of ASCII spaces.
- `【%16s】` → `"%16s"` (brackets are not in the allowed character set).
