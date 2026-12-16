# Final Fantasy VIII — glossary and translation notes

All renderings are from the Japanese. Name codes: `{03:30}` Squall, `{03:34}` Rinoa (the
player can rename them). `{0E:xx}` inserts a place name from the engine's table
(`{0E:22}` Balamb, `{0E:20}` Galbadia, `{0E:23}` Dollet, ...): write the sentence so the
inserted name reads naturally ("{0E:22} Garden").

## Format conventions (FF8 field text)
- The speaker's name stands on its own line, as in the Japanese; the speech follows in
  double quotes. Continuation lines keep their one-space indent (Japanese full-width space).
- Thoughts in （ ） stay in ( ). Choice lists (one option per line) have no quotes.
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
| ラグナくん (Kiros) | Laguna-kun | Kiros's teasing narration ends "..., it seems" |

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
- チキン野郎 = chicken boy.

## Items and quotes
- 「『X』を手にいれた！」 → Received 'X'! ; bare 『X』を手にいれた！ → Received "X"!
- Stretched vowels (ー) are spelled out ("Whaaat"); "~" only where the Japanese has ～.
