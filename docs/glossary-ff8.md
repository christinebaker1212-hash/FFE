# Final Fantasy VIII — glossary and translation notes

All renderings are from the Japanese. Name codes: `{03:30}` Squall, `{03:34}` Rinoa (the
player can rename them). `{0E:xx}` inserts a place name from the engine's table
(`{0E:22}` Balamb, `{0E:20}` Galbadia, `{0E:23}` Dollet, ...): write the sentence so the
inserted name reads naturally ("{0E:22} Garden").

## Format conventions (FF8 field text)
- The speaker's name stands on its own line, as in the Japanese; the speech follows in
  double quotes. Continuation lines keep their one-space indent (Japanese full-width space).
- Thoughts in （ ） stay in ( ). Choice lists (one option per line) have no quotes.
- A spoken line or thought ends with a full stop (or ? for a question) even where the Japanese
  closes 」 / ） bare; see `tools/ff8/punct.py`.
- 『 』 (titles, terms, radio voices) become double quotes; inside a quoted line they become
  single quotes. 【 】 on signs become [ ].
- `……` → `...`; `…………` → `......`. `！？` / `？！` kept as `!?` / `?!`.
- `{09:xx}` pauses, `{06:xx}` colour and `{05:xx}` button icons stay at the matching word.
- Line and page structure is the same as the Japanese; English lines stay within the screen
  (checked by `tools/ff8/tr.py check`).
- Developer/test strings (e.g. "てすと", "キスティス登場ムービー") are translated too.

## People
| Japanese | English | Note |
|---|---|---|
| スコール | Squall | |
| リノア | Rinoa | |
| キスティス / トゥリープ先生 | Quistis / Instructor Trepe | 先生 for Garden teachers = Instructor |
| ゼル | Zell | |
| セルフィ | Selphie | |
| アーヴァイン | Irvine | |
| サイファー | Seifer | |
| 風神 / 雷神 | Fujin / Raijin | |
| ラグナ / キロス / ウォード | Laguna / Kiros / Ward | |
| エルオーネ | Ellone | |
| イデア / 魔女イデア | Edea / Witch Edea | |
| ママ先生 | Mama Teacher | what the orphans called Edea |
| シド学園長 | Headmaster Cid | 学園長 = Headmaster |
| マスター・ノーグ | Master Norg | Shumi |
| ドープ駅長 | Stationmaster Dope | F.H. leader |
| カドワキ先生 | Dr. Kadowaki | school doctor; Cid calls her "Mrs. Kadowaki" (カドワキさん) |
| シュウ | Xu | |
| 会員Ｎｏ．１０９ | Member No. 109 | Trepe fan club |
| スペード / ハート / ダイヤ | Spade / Heart / Diamond | CC Group |

## Terms
| Japanese | English | Note |
|---|---|---|
| 魔女 | Witch | |
| ＳｅｅＤ / ＳｅｅＤ試験 / 実地試験 | SeeD / SeeD exam / field exam | |
| Ｇ．Ｆ． | G.F. | |
| ガーデン | Garden | |
| 傭兵 | mercenary | |
| 指導教官 | instructor | |
| 保健室 | infirmary | |
| マスター派 / 学園長派 | Master's faction / Headmaster's faction | |
| シュミ族 | Shumi tribe | |
| ＣＣ団 / 四天王 | CC Group / Big Four | |
| カードプリンス | Card Prince | |
| 委員長 | Chairman | |
| 宇宙 (card rules) | Space | |
| 移動装置 | mobile device | the Garden's propulsion |

## Card rules
オープン Open · セイム Same · プラス Plus · ランダムハンド Random Hand · サドンデス Sudden Death ·
リトライ Retry · ウォールセイム Wall Same · エレメンタル Elemental

## Places
バラム Balamb · ガルバディア Galbadia · ドール Dollet · Ｆ．Ｈ． F.H. · イデアの家 Edea's House
· エスタ Esta · トラビア Trabia · セントラ Centra · ティンバー Timber · ウィンヒル Winhill ·
ルナティックパンドラ Lunatic Pandora · ルナティックパンドラ研究所 Lunatic Pandora Laboratory ·
ラグナロク Ragnarok · Ｄ地区収容所 D-District Prison · アフロラ・パブ Aphrora Pub ·
ガーデン東駅 Garden East (Station) · シュミ族の村 Shumi village

## More people and names
| Japanese | English | Note |
|---|---|---|
| オダイン博士 | Dr. Odine | archaic "forsooth" voice for 〜でおじゃる |
| ムンバ | Moomba | |
| ラグナおじさん | Uncle Laguna | what Ellone calls him |
| エル / エルおねえちゃん | Elle / Sis | |
| 魔女の騎士 | Witch's Knight | |
| アルティミシア | Ultimecia | |
| ピエット | Piet | |
| ハイン | Hyne | |
| 白いＳｅｅＤ | White SeeD | |
| ビンザー・デリング | Vinzer Deling | 終身大統領 = President-for-Life |
| ティンバー・マニアックス | Timber Maniacs | |
| 森のフクロウ / 森のキツネ / 森のカモ | Forest Owls / Forest Foxes / Forest Pigeons | カモ "sucker" pun kept with "pigeons" |
| 長老 / 長老のおつき / おつきの声 | Elder / Elder's Attendant / Attendant's Voice | Shumi; the attendant's す tic = ", yup" |
| ラグナ殿 | Sir Laguna | Shumi usage; Selphie's ラグナ様 is also "Sir Laguna" |
| 像を造る者 / 像を造るはずの者 | Statue Maker / Would-Be Statue Maker | |
| ツクリテ | Crafter | name = "maker"; F.H.'s 『創り手』 = 'crafters' |
| 釣りじいさん | Old Fisherman | uses "ye", "ain't" |
| ラグナくん (Kiros) | Laguna / our Laguna | no suffix (see "Tildes, stretches and honorifics"); Kiros's teasing narration is "our Laguna ..., it seems" |

## Shumi stones (wordplay)
The five stones 青石・風石・命石・影石・水石 spell あかいかみ (Moomba's "red hair") from their
first kana. In English they are named so that the initials spell **FLAME**:
Fount Stone (水), Life Stone (命), Azure Stone (青), Mistral Stone (風), Eclipse Stone (影).
紅い髪 is "flame-red hair" wherever the sculptor raves about Moomba.

## Voices
- Selphie and Kansai/folksy speakers: "y'all", "ain't", "reckon". Trabia students: folksy/Southern.
- Raijin: "ya know". Fujin: single ALL-CAPS words.
- Watts's ッス: ", sir". Zone: "thankyu~". Galbadian soldiers' であります: ", I report!" / "sir!".
- Old folks with じゃ: "ye". Toothless だお: th-lisp. Small children: w for r/l.
- Sleep talk ムニャ: "mumble". Robots written in katakana: misspelled caps ("WELCUM").
- チキン野郎 = chicken shit (野郎 is coarse; not "chicken boy"); Selphie's ブタ野郎 pun = pig shit.

## Items and quotes
- 「『X』を手にいれた！」 → Received 'X'! ; bare 『X』を手にいれた！ → Received "X"!
- Stretched vowels (ー) are spelled out ("Whaaat"); "~" only where the Japanese has ～, and only at the end of a sentence (see below).
- フェニックスの尾 → Phoenix Down (the project owner's choice).
- 決定ボタン (PocketStation) → OK button.

## Menu / Information terms
| Japanese | English | Note |
|---|---|---|
| 特殊技 | special move | 必殺技 (Tonberry) = Deathblow |
| 連続剣 / フィニッシュブロー | Flurry / Finisher | Squall |
| 始末剣 | Dispatch | Seifer's command (kept distinct from Finisher) |
| デュエル / スロット / 青魔法 / コンバイン / ヴァリー / ショット / 魔導 | Duel / Slot / Blue Magic / Combine / Vari / Shot / Sorcery | |
| 精製 / Ｘ魔法精製 | refine / X Refine | recipe lines: "A xN refines into B xM" |
| 使用条件 / 効果 / 解説 / 対象 | Requirement / Effect / Notes / Target | Information pages |
| 変化させる / 解除する | Caused by / Removed by | status pages |
| 戦闘不能 | KO | 即死 = Instant Death |
| 方向キー / 光通信 | D-pad / Infrared Link | |
| コチョコボ / おでかけチョコボＲＰＧ | baby chocobo / Chocobo Outing RPG | |
| 連鎖 | Chain | card trade rules One/Direct/Diff/Full |
| 魔 (element) | Demon | |
| 疑似魔法 | pseudo-magic | |
| 電波障害 | radio interference | |
| 月の涙 / 大石柱 / ティアーズ・ポイント | Lunar Tears / Great Stone Pillar / Tears' Point | |
| アデル・セメタリー / ＭＤ層 / セントラ・シェルター | Adel Cemetery / MD Level / Centra Shelter | |
| 神聖ドール帝国 / ドール公国 | Holy Dollet Empire / Dukedom of Dollet | |
| 名もなき王の墓 / 炎の洞窟 | Tomb of the Nameless King / Fire Cavern | |
| 大海のよどみ / 海洋探査人工島 | Still Deep Sea / Ocean Research Island | |
| 海岸駅 / 大塩湖 | Seaside Station / Great Salt Lake | |
| オダイン・グッズ / 竜機 | Odine Goods / dragon machine | |
| Ｈ・Ｄケーブル | H.D. cable | |
| ジュリア・ハーティリー / フューリー・カーウェイ | Julia Heartilly / Fury Caraway | |
| オメガのあかし | Proof of Omega | |
| {03:40} / {03:60} | Angelo (dog) / Boko (chocobo) | default names |
| ブラック・ウィドウ / アイアン・クラッド | Black Widow / Iron Clad | Libra: nicknames of BGH251F2 and the Galbadian mobile weapon |
| 歩数ダメージ | Step Damage | Libra (Tonberry); no ability of that name elsewhere |
| 波動砲 | Pulse Cannon | as in Mega / Petit Pulse Cannon |

## Libra descriptions (script/ff8/battle/libra.json)
- The window does not wrap: the English is pre-wrapped at word boundaries (a break may follow a
  hyphen) to at most 134 px and 8 lines (`tools/ff8/libra.py` checks both). Paragraphs that
  open with a full-width space in the Japanese open with one space.
- The Japanese line breaks are only box wraps (often mid-word), so the English rewraps.

## Tildes, stretches and honorifics
Not a localization: nothing is added, cut or swapped for an English cultural equivalent. Only the
notation follows conventional English, so the line reads with the same sound and timing as the Japanese.
- **～ at the end of a sentence or utterance stays** ("I know, I know~", "Do tell~", "right~?",
  "Too baaad~.", before `{01}`, a pause code, a closing quote or ♪).
- **～ inside a word or a sentence becomes a stretched vowel** on the English word's stressed vowel,
  2-3 extra letters ("The~re" -> "Theeere", "wai~t" -> "waaait", 待て待て待て～ -> "Wait, wait,
  waaait!"). A drawn-out interjection before a comma is spelled out the same way ("Ahhh,", "Heeey,",
  "Mooornin',").
- **A lilting ～ mid-sentence** (list rhythm, sing-song clause ends) is dropped; if the Japanese ～
  closes the whole line, move it to the English sentence end ("I have a confession~.", "This is an
  order~.").
- ～ used as a katakana long vowel (ベルガ～ル, ハイパ～, でんじゃら～す, か～どり～だ～) is not a
  stretch: plain English word. Range ～ (1～A) is "to".
- Long screams that the Japanese writes long (あーーーーーーー) stay long in English; the length is
  part of the timing.
- Never more than "!!": ！！！ is written "!!".
- **Honorifics:** no Japanese suffixes in the English.
  - 様 -> Lord / Lady / Sir / Master; 殿 -> Sir / "the honorable" (by speaker).
  - さん for polite distance -> Mr. / Ms. (ちばさん -> "Mr. Chiba", マスターさん -> "Mister Owner");
    otherwise the bare name.
  - くん / ちゃん -> the bare name (Caraway's {03:30}君 -> "{03:30}", シャダンちゃん -> "Shadan").
  - Where the suffix itself carries tone, put the tone in English words: Laguna's mock-formal
    キロスくん、ウォードくん -> "my dear Kiros, my dear Ward"; Ward's teasing ラグナくん -> "Mister Laguna";
    Kiros's narrating ラグナくん -> "our Laguna"; Rinoa's キニアスくん -> "Mr. Kinneas"; mascot and
    debug names (いちげきくん, ビッグスくん) -> "Mr. One-Hit", "Mr. Biggs".
