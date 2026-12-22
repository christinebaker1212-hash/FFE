# Final Fantasy IX — glossary and translation notes

All renderings are made from the Japanese alone. Check this file before writing any new string;
the tables below are generated from the script files (names there are the single source), the
notes are written by hand. `tools/ff9/cons.py` reports every row whose Japanese contains a listed name
and whose English does not.

## Format conventions
- Speaker name on its own line, then the speech in straight double quotes (the USA font has no straight
  double quote, so the builder shows them as the font's opening and closing quote glyphs).
- The Japanese opens a speech with 「 and never closes it; the English closes it, before the choices if
  there are any. Every spoken line and thought ends with a full stop, `!`, `?`, `~` or `...`.
- （ ） thoughts and whispers stay in ( ). 『 』 and “ ” inside a speech become single quotes; “霧” in
  narration is "Mist" in double quotes.
- `……` → `...`; ～ → `~` or a stretched vowel; `!?` and `!!` are kept.
- In the stored English `/` is a forced line, `//` a blank line, `\/` a real slash, `>>` starts the choices.
  All other line breaks are made by the builder.
- `^nn` pauses, `{0F}`/`{46}` event signals, icons and variables stay at the matching word.
- A row holding only `……` keeps an empty `en`; the builder writes `...` for it.
- Katakana-spoken lines (Dark Phantom, Dahaka, the defense system, 344:209-233) are in CAPITALS.
- Developer and test strings are translated too ("SE: explosion", "FMV: ...", "CD version ends here").

## Characters: names and voices
| Japanese | English | Voice |
|---|---|---|
| ジタン | Zidane | casual, cocky; calls Steiner "old man", Tot "Doc" |
| ビビ | Vivi | timid, short sentences, stutters |
| ダガー / ガーネット=ティル=アレクサンドロス / セーラ | Dagger / Garnet Til Alexandros / Sarah | formal, no contractions, slowly loosening; "Mother", "Uncle" (Cid) |
| スタイナー (アデルバート) | Steiner (Adelbert) | bombastic, archaic; 貴様 "knave", "Princess", "Master Vivi", "Lady Eiko" |
| フライヤ | Freya | archaic, formal, no contractions |
| クイナ | Quina | broken pidgin: no copula or articles, "I no ..." |
| エーコ=キャルオル | Eiko (Carol) | bratty, lively, often calls herself Eiko |
| サラマンダー / 焔〈ほむら〉色のサラマンダー | Salamander / the flame-red Salamander | terse |
| ベアトリクス | Beatrix | formal; "slayer of a hundred", 女将軍 "woman general" |
| ブラネ | Brahne | regal and coarse |
| クジャ | Kuja | silky, theatrical |
| ガーランド | Garland | solemn, no contractions; テラの管理者 "keeper of the planet" |
| ミコト, ジェノム | Mikoto, Genomes | flat, no contractions |
| シド大公 (シド=ファブール) | Grand Duke Cid (Cid Fabool, the ninth) | as a buri bug ", buri"; as a frog ", ribbit" |
| ヒルダ | Grand Duchess Hilda | refined |
| 文臣オルベルタ / ゼボルト | Minister Olberta / Chief Engineer Zebolt | formal / Scots-ish "I tell ye" |
| ゾーン / ソーン | Zorn / Thorn | ", so it is" / ", so it be" |
| バクー | Baku | rough |
| シナ | Cina | rustic: ", I reckon", ", y'hear" |
| ゼネロ, ベネロ, ゲネロ, デネロ, ペネロ | Zenero, Benero, Genero, Denero, Penero | ", yup" / ", nope" (the -ko sisters "yuppy" / "nopey") |
| マーカス | Marcus | ", bro" |
| ブランク | Blank | casual, drops g's |
| ルビィ | Ruby | folksy ("ain't", "ya") |
| トット先生 | Doctor Tot | elderly, polite |
| ラニ | Lani | haughty lady |
| 焔〈ほむら〉色の髪の男 | Flame-Haired Man | terse |
| ラムウ (雷帝) | Ramuh (Thunder Emperor) | solemn, archaic |
| フラットレイ / パック王子 | Fratley / Prince Puck | formal / cheeky |
| クエール / クワン | Quale / Quan | like Quina, more solemn |
| クイーン・ステラ | Queen Stella | ", don't you know", royal "we" |
| エリン | Erin | "siiir" |
| ロウェル | Lowell Bridges | stretched showbiz English |
| 黒魔道士n号 | Black Mage No. n | childlike; No. 288 thoughtful |
| 黒のワルツn号 | Black Waltz No. n | menacing |
| モーグリ | moogles | ", kupo"; Morrison a very polite butler, the Kansai moogle a gangster |
| モグオ | Mogo | the world-map moogle |
| モグ (マダイン・サリ) | Mog | female |
| デブチョコボ, チョコ, メネ | Fat Chocobo, Choco, Mene | Choco is "it" |
| ドワーフ | dwarves | Scots; ラリホー "Lali-ho!" |
| 料理人 | cooks | ", yeees" |
| (リンドブルム) | Lindblum Chef | lisps |
| 青白い顔のサム | Pale-Faced Sam | coughs ", hack" |
| (card stadium guide) | Card Game Guide | rhymes, ends ", hoy!" |

## Places
| Japanese | English | Note |
|---|---|---|
| アレクサンドリア / 城下町 / 尖塔 | Alexandria / castle town / steeple | |
| リンドブルム | Lindblum | 商業区 Commercial, 劇場街 Theater, 工場区 Factory District |
| 天竜の門 / 竜の星の門 / 水竜の門 / 地竜の門 | Sky Dragon / Dragon Star / Water Dragon / Earth Dragon Gate | |
| 会議室 / 大公の間 / 客室 / 見張り台, 展望台 | conference room / Grand Duke's chamber / guest room / lookout tower | |
| ブルメシア / クレイラ | Burmecia / Cleyra | 大聖堂 Cathedral, 風車広場 Windmill Plaza, 水車広場 Water Wheel Plaza |
| トレノ | Treno | カードスタジアム Card Stadium, オークション会場 auction hall |
| ダリ / 魔の森 / 氷の洞窟 | Dali / Evil Forest / Ice Cavern | |
| ギザマルークの洞窟 | Gizamaluke's Grotto | |
| 南ゲート / 北ゲート | South Gate / North Gate | ボーデン Boden, メリダ Merida, ブルメシア, トレノ Arch |
| 山頂の駅 | Summit Station | |
| ガルガン・ルー / フォッシル・ルー | Gargan Rue / Fossil Rue | |
| ピナックルロックス | Pinnacle Rocks | |
| コンデヤ・パタ | Condeya Pata | |
| 黒魔道士の村 | Black Mage Village | |
| マダイン・サリ | Madain Sari | 召喚壁 Summoning Wall, 召喚塚 summoning mound |
| イーファの樹 | Iifa Tree | (イーファの樹の役目) Soul Divider |
| 聖地 | 'Sanctuary' | dwarves' word |
| 砂の魔宮 / キエラ砂漠 | Desert Demon Palace / Kiera Desert | |
| ウイユヴェール / シアウェイズキャニオン | Oeilvert / Shearways Canyon | |
| エスト・ガザ / グルグ火山 | Esto Gaza / Gurgu Volcano | |
| イプセンの古城 | Ipsen's Old Castle | |
| ダゲレオ | Daguerreo | |
| ク族の沼 / クワン洞 | Swamp of the Ku / Quan's Cave | |
| サルベージュ諸島 / パームネル | Salvage Archipelago / Palmnel | |
| 霧の大陸 / 外側の大陸 / 忘れ去られた大陸 / 閉ざされた大陸 | Mist / Outer / Forgotten / Closed Continent | |
| 輝く島 | Shining Island | |
| 水 / 火 / 土 / 風の祠 | Water / Fire / Earth / Wind Shrine | |
| テラ / ガイア / ブラン・バル / パンデモニウム | Terra / Gaia / Bran Bal / Pandemonium | |
| 記憶の場所 / クリスタルワールド | Place of Memories / Crystal World | |
| チョコボの森 / 入り江 / 空中庭園 / 桃源郷 | Chocobo's Forest / Inlet / Sky Garden / Paradise | the Fat Chocobo calls it a Shangri-la |
| シーテンス氷原 / トリクァイキス大平野 / ノールッチ高原 | Citence Ice Field / Triquaikis Plains / Norucci Highlands | |

## Vehicles, organizations, terms
| Japanese | English | Note |
|---|---|---|
| 劇場艇プリマビスタ | theater ship Prima Vista | |
| カーゴシップ / レッドローズ / ブルーナルシス / インビンシブル | cargo ship / Red Rose / Blue Narcissus / Invincible | |
| ヒルダガルデ1号 / 2号 / 3号 | Hilda Garde 1 / 2 / 3 | |
| 鉄馬車 (ベルクメア) | iron carriage (Berkmea) | |
| エアキャブ / トロッコ / 霧機関 | aircab / trolley / Mist engine | |
| タンタラス | Tantalus | |
| プルート隊 / ベアトリクス隊 | Pluto Squad / Beatrix Squad | |
| 竜騎士 / 召喚士一族 / 聖なる審判 | dragon knight / summoner clan / holy judgment | |
| 霧 | the Mist, 'Mist' where the Japanese marks it “霧” | |
| 霧の魔獣 | demon beast of the Mist | |
| 魂の循環 / 魂の道 | circulation of souls / 'the path of souls' | |
| 器 / 死神 | vessel / reaper | |
| 宝珠 / 宝珠のかけら | jewel / fragment of the jewel | |
| ブリ虫 | buri bug | |
| モグネット本部 / アレ | Mognet Headquarters / "that stuff" | |
| クポの実 | Kupo Nut | |
| ここほれ!チョコボ | Dig Here! Chocobo | |
| チョコグラフ / 模様のある石版 | Chocograph / Patterned Slab | |
| クチバシLv | Beak Lv | |
| 合成屋 | synthesis shop; synthesist (the person) | |
| ATE | ATE (Active Time Event) | |
| まんまるカステラ | Roly-Poly Castella | |
| 『君の小鳥になりたい』 etc. (plays) | 'I Want to Be Your Little Bird', 'Wishing on a Star', 'I Wanted to Be a Moogle 2' | |

## References inside the game
- Pinnacle Rocks, 'The Story of the Heroes': Final Fantasy II (Josef, Nelly, Borghen, Adamantaimai,
  Goddess's Bell, snowfield cave) — same spellings as this repo's FF2.
- Four-Armed Man = Gilgamesh; Enkidu, 'Gil', Excalipur.
- Mole names Sura, Leo, Une, Mae.


## Speakers and people (`script/ff9/speakers.json`)
Every name that appears as a speaker line.


### Speakers
| Japanese | English |
|---|---|
| ブランク | Blank |
| シナ | Cina |
| バクー | Baku |
| マーカス | Marcus |
| ルビィ | Ruby |
| レア王 | King Leare |
| 指揮者 | Conductor |
| トランペット奏者 | Trumpeter |
| シンバル奏者 | Cymbalist |
| ドラム奏者 | Drummer |
| バイオリン奏者 | Violinist |
| 白いフードの女の子 | White-Hooded Girl |
| ガーネット | Garnet |
| ????(プルート隊No.?) | ???? (Pluto Squad No.?) |
| ゼネロ | Zenero |
| べネロ | Benero |
| ベネロ | Benero |
| コーネリア | Cornelia |
| ブラネ女王 | Queen Brahne |
| パック | Puck |
| ハーゲン(プルート隊No.8) | Hagen (Pluto Squad No.8) |
| ワイマール(プルート隊No.7) | Weimar (Pluto Squad No.7) |
| ゾーン | Zorn |
| ソーン | Thorn |
| アレクサンドリア兵 | Alexandrian Soldier |
| プルート隊隊長 | Pluto Squad Captain |
| ベアトリクス | Beatrix |
| ブルツェン(プルート隊No.2) | Blutzen (Pluto Squad No.2) |
| コッヘル(プルート隊No.3) | Kochel (Pluto Squad No.3) |
| トジェボン(プルート隊No.5) | Trebon (Pluto Squad No.5) |
| メルゲントハイム(プルート隊No.9) | Mergentheim (Pluto Squad No.9) |
| もりつけ名人 | Serving Master |
| コック長 | Head Chef |
| かまど名人 | Stove Master |
| たまねぎ名人 | Onion Master |
| たまご名人 | Egg Master |
| 学者 | Scholar |
| ラウダ(プルート隊No.4) | Lauda (Pluto Squad No.4) |
| バイロイト(プルート隊No.6) | Bayreuth (Pluto Squad No.6) |
| アレクサンドリア女兵 | Alexandrian Woman Soldier |
| モンティ | Monty |
| スティルツキン | Stiltzkin |
| 黒のワルツ1号 | Black Waltz No. 1 |
| ダリ村の若者 | Dali Youth |
| ブラネ | Brahne |
| 兵士 | Soldier |
| 上級兵 | Senior Soldier |
| 駅員 | Station Attendant |
| 作業員 | Worker |
| 老人ウマエーダ | Old Man Umaeda |
| 話の長い老人ウマエーダ | Long-Winded Old Man Umaeda |
| 文臣オルベルタ | Minister Olberta |
| 船乗り | Sailor |
| 技師見習 | Apprentice Engineer |
| ゼボルト機関長 | Chief Engineer Zebolt |
| シド | Cid |
| じいさん | Old Man |
| はだかの兵士 | Naked Soldier |
| 新兵 | Recruit |
| ブルメシア兵 | Burmecian Soldier |
| 船乗りの女の子 | Sailor Girl |
| 船乗りのエリン | Erin the Sailor |
| 士官 | Officer |
| 行商人 | Peddler |
| 女の声 | Woman's Voice |
| 老人 | Elderly Man |
| 謎の少女 | Mysterious Girl |
| クジャ | Kuja |
| 小さな女の子 | Little Girl |
| 村の男 | Village Man |
| 村の女 | Village Woman |
| ドワーフ族の男 | Dwarf Man |
| 道知りのカンスケ | Kansuke the Pathfinder |
| 客むかえのミチヨ | Michiyo the Greeter |
| 水とぎのオシズ | Oshizu the Water Polisher |
| 大麦ぐらいのスエキチ | Suekichi the Barley Eater |
| 犬追いのデンスケ | Densuke the Dog Chaser |
| 具売り娘オハツ | Ohatsu the Peddler Girl |
| 実運びのサンキチ | Sankichi the Fruit Carrier |
| 番つがいのウコン | Ukon of the Paired Guard |
| 番つがいのサコン | Sakon of the Paired Guard |
| 金つみのトウマ | Toma the Gold Piler |
| 茶ききのゼンベエ | Zenbei the Tea Taster |
| かしまし娘ユウ | Yu the Chatterbox |
| 鳥やどりのカンナ | Kanna the Bird Roost |
| 空筒のギヘエ | Gihei the Empty Barrel |
| 石づちのゴンスケ | Gonsuke the Stone Mallet |
| 神かつぎのカンゾー | Kanzo the God Bearer |
| 木組みのガジロー | Gajiro the Timber Framer |
| 光取りのオミツ | Omitsu the Light Catcher |
| 根走りのキクノスケ | Kikunosuke the Root Runner |
| 空見のカスミ | Kasumi the Sky Watcher |
| 門まつりのキンタ | Kinta the Gate Worshiper |
| 天守りのカツミ | Katsumi the Heaven Keeper |
| 裏通りのジャック | Alleyway Jack |
| 女の子 | Girl |
| ネズミの子 | Rat Child |
| 男 | Man |
| ばあさん | Old Woman |
| ガイド | Guide |
| カバオ | Kabao |
| 赤魔道士の男 | Red Mage Man |
| 店主アシュリー | Shopkeeper Ashley |
| マギー | Maggie |
| ミック | Mick |
| ダグ | Doug |
| 店主 | Shopkeeper |
| ライアン | Ryan |
| 合成屋 | Synthesist |
| 合成屋の妻 | Synthesist's Wife |
| 花売り | Flower Seller |
| 貴族の女 | Noblewoman |
| 貴族の男 | Nobleman |
| 男の子 | Boy |
| チケット屋 | Ticket Seller |
| とんがりボウシの男の子 | Pointy-Hatted Boy |
| かばおばさん | Hippo Lady |
| さかなおやじ | Fish Man |
| ニコライ | Nikolai |
| ネコ好きトム | Tom the Cat Lover |
| 元船乗りのおじいさん | Old Former Sailor |
| イリア | Ilia |
| クポ | Kupo |
| 看板屋のダンテ | Dante the Sign Maker |
| モグロー | Mogro |
| モグゾー | Mogzo |
| モッシュ | Mosh |
| モアナ | Moana |
| モス | Moss |
| アルテミシオン | Artemicion |
| ドラムのザック | Zack the Drummer |
| クワン | Quan |
| クエール | Quale |
| 杜の神官キルデア | Forest Priest Kildea |
| 砂の神官サトレア | Sand Priest Satrea |
| 月の巫女クレア | Moon Maiden Claire |
| ブルメシア兵ディン | Burmecian Soldier Din |
| ブルメシア兵ギド | Burmecian Soldier Gid |
| ブルメシアの民レアリー | Burmecian Learie |
| ブルメシア兵ダン | Burmecian Soldier Dan |
| ブルメシアの子カブ | Burmecian Child Cub |
| ブルメシアの子コブ | Burmecian Child Cob |
| 夜の神官ドネガン | Night Priest Donnegan |
| 花の巫女シャロン | Flower Maiden Sharon |
| 水の巫女シャノン | Water Maiden Shannon |
| ブルメシア王 | King of Burmecia |
| クレイラ大祭司 | High Priest of Cleyra |
| 星の巫女ニーナ | Star Maiden Nina |
| 樹の神官ウィラン | Tree Priest Willan |
| 空の神官ミュラン | Sky Priest Mullan |
| 風の巫女アイリーン | Wind Maiden Irene |
| 陽の神官フレディ | Sun Priest Freddie |
| ブルメシア兵ジル | Burmecian Soldier Gil |
| ブルメシアの民ロレーナ | Burmecian Lorena |
| 看板娘エブ | Eve the Poster Girl |
| バイトのマリー | Mary the Part-Timer |
| バイトのジェフ | Jeff the Part-Timer |
| トルード | Trude |
| 宿屋の親父ハル | Hal the Innkeeper |
| 孝行娘スライ | Dutiful Daughter Slai |
| やんちゃ娘マリン | Mischievous Marin |
| わんぱく小僧ヤチャ | Rascal Yacha |
| 鼻たれ小僧グド | Snot-Nosed Gudo |
| 村長カプー | Village Chief Kapu |
| 村の男ヤフ | Villager Yaff |
| スライの父 | Slai's Father |
| エイシャ | Eisha |
| クリスタ | Christa |
| 見張り | Lookout |
| 村の若者 | Village Youth |
| モグミ | Mogmi |
| モグタ | Mogta |
| 少女 | Young Girl |
| モリッド | Morrid |
| 畑のおばば | Field Granny |
| 黒のワルツ2号 | Black Waltz No. 2 |
| 黒のワルツ3号 | Black Waltz No. 3 |
| 街のごろつき | Town Thug |
| 酔っぱらい | Drunk |
| 父親 | Father |
| 息子 | Son |
| カードゲーム案内人 | Card Game Guide |
| カード売り | Card Seller |
| クイーン・ステラ | Queen Stella |
| 召し使い | Servant |
| 盗賊風の男 | Thief-Like Man |
| 女冒険者 | Woman Adventurer |
| 酒場のアネゴ | Tavern Sis |
| 酒場のオヤジ | Tavern Keeper |
| マリオ | Mario |
| ナタリー | Natalie |
| 店番 | Shop Clerk |
| 大工 | Carpenter |
| 貴族の紳士 | Noble Gentleman |
| 貴族の青年 | Young Nobleman |
| 貴族の婦人 | Noble Lady |
| 冒険者 | Adventurer |
| 番兵 | Guard |
| 4本腕の男 | Four-Armed Man |
| ウェイトレス | Waitress |
| オークショニア | Auctioneer |
| 学者風の男 | Scholarly Man |
| トット | Tot |
| モグジロー | Mogjiro |
| モグタロー | Mogtaro |
| ク族 | Ku |
| 車掌 | Conductor |
| 鉄馬車マニア | Iron Carriage Maniac |
| コック | Cook |
| バイト見習いのジェフ | Jeff the Trainee Part-Timer |
| 背の低いゲート兵 | Short Gate Guard |
| 背の高いゲート兵 | Tall Gate Guard |
| 作業員のハンス | Hans the Worker |
| 工事人 | Construction Worker |
| プーのジェフ | Jeff the Jobless |
| まじめそうな青年 | Earnest-Looking Young Man |
| 機械主任 | Machinery Chief |
| ウェイ | Wei |
| ガル | Gal |
| グレイ | Gray |
| 謎の男 | Mysterious Man |
| ラウダ(プルート隊No.5) | Lauda (Pluto Squad No.5) |
| カバオ(レベル) | Kabao (Level ) |
| 花売り娘 | Flower Girl |
| トムの母 | Tom's Mother |
| 武器屋 | Weapon Dealer |
| ゲネロ | Genero |
| アシュリー | Ashley |
| 村長の妻 | Village Chief's Wife |
| 村長の娘 | Village Chief's Daughter |
| 村長の息子 | Village Chief's Son |
| ミシェル | Michelle |
| おばあさん | Grandmother |
| ミコト | Mikoto |
| 火のガーディアン | Fire Guardian |
| 土のガーディアン | Earth Guardian |
| 風のガーディアン | Wind Guardian |
| ラムウ | Ramuh |
| にぎやかな女 | Lively Woman |
| ラニ | Lani |
| 焔〈ほむら〉色の髪の男 | Flame-Haired Man |
| 焔色の髪の男 | Flame-Haired Man |
| 調べ物をしている男 | Man Doing Research |
| 読書好きの女 | Woman Who Loves Reading |
| 読書好きな男 | Man Who Loves Reading |
| 合成屋のじじい | Old Coot Synthesist |
| 読書室司書 | Reading Room Librarian |
| 若者 | Youth |
| 船員 | Crewman |
| ラグー | Ragu |
| リリアン | Lillian |
| カウンターの女 | Woman at the Counter |
| バンス | Bunce |
| ルシェラ | Luchera |
| ピクルスばあさん | Granny Pickles |
| 青白い顔のサム | Pale-Faced Sam |
| 料理人 | Chef |
| ヤップ | Yap |
| おじいさん | Grandfather |
| ロッチ | Roche |
| チェレン | Cheren |
| 司祭テウドール | Priest Theodore |
| ロックじいさん | Grandpa Rock |
| マーシャ | Marsha |
| エレナ | Elena |
| バラキ | Baraki |
| ロスコ | Roscoe |
| ガス | Gus |
| エプロン姿の女 | Aproned Woman |
| ティファニー | Tiffany |
| ポプリばあさん | Granny Potpourri |
| ドラグース | Dragoos |
| アリス | Alice |
| ウェイン | Wayne |
| ドルフ | Dolph |
| 赤魔道士の女 | Red Mage Woman |
| フィリッポ | Filippo |
| ポンチョ | Poncho |
| 買い物客 | Shopper |
| 小隊長 | Platoon Leader |
| じじい | Old Coot |
| ティム | Tim |
| ポッポじいさん | Grandpa Poppo |
| トーマス | Thomas |
| リタ | Rita |
| ロウェル | Lowell |
| 芸術家志望のミケル | Michael the Aspiring Artist |
| マリアンヌ | Marianne |
| 会員番号28番 | Member No. 28 |
| 会員番号36番 | Member No. 36 |
| 会員番号29番 | Member No. 29 |
| 会員番号12番 | Member No. 12 |
| 会員番号44番 | Member No. 44 |
| 会員番号3番 | Member No. 3 |
| ファンクラブ会長 | Fan Club President |
| スタッフ | Staff |
| 着ぐるみの男 | Man in Costume |
| 会員番号56番 | Member No. 56 |
| ハンク | Hank |
| ヤコフ | Yakov |
| マロロ | Mororo |
| ビリー | Billy |
| ルプタ | Rupta |
| ウィジット | Widget |
| シグじいさん | Grandpa Sig |
| クージョー | Cujo |
| ルドルフ | Rudolph |
| ニミッツ | Nimitz |
| マーガレットばあさん | Granny Margaret |
| トーレス | Torres |
| ハンナ | Hannah |
| ヒサリン | Hisarin |
| リョウ | Ryo |
| ウズ | Uz |
| プリシラ | Priscilla |
| グッポじいさん | Grandpa Guppo |
| 村の彫刻家 | Village Sculptor |
| 若い女 | Young Woman |
| カードマニアのゴン | Gon the Card Maniac |
| 文官 | Civil Officer |
| 宿屋の主人 | Innkeeper |
| 突如あらわれた男 | Man Who Suddenly Appeared |
| フラットレイ | Fratley |
| ガーランド | Garland |
| モリスン | Morrison |
| モチャ | Mocha |
| モコ | Moko |
| モグ | Mog |
| モーネル | Mornel |
| チモモ | Chimomo |
| 盗掘屋 | Tomb Raider |
| 女性 | Woman |
| ヒルダ | Hilda |
| 若い男 | Young Man |
| 技師 | Engineer |
| マロン | Marron |
| リンドブルム兵 | Lindblum Soldier |
| クリス | Chris |
| 油屋のセス | Seth the Oil Seller |
| アリシア | Alicia |
| モリー | Molly |
| デボン | Devon |
| 芸術修行中のミケル | Michael the Art Student |
| リンドブルム士官 | Lindblum Officer |
| ジャスティン | Justin |
| 技師のガビン | Gavin the Engineer |
| 技師ガビン | Engineer Gavin |
| アレクサンドリア将校 | Alexandrian Officer |
| 現場監督 | Site Foreman |
| よくサボる大工 | Slacker Carpenter |
| 職人 | Craftsman |
| 若い女性 | Young Lady |
| 街ゆく老人 | Old Man Passing By |
| ジョバンナ(妹) | Giovanna (Sister) |
| オリビエ(兄) | Olivier (Brother) |
| 大工の親方 | Master Carpenter |
| 親方の弟子 | Master's Apprentice |
| 大工の見習い | Apprentice Carpenter |
| 女性客 | Woman Customer |
| 工場で働いていた技師 | Engineer from the Factory |
| 頑固じいさん | Stubborn Grandpa |
| カードの達人 | Card Expert |
| カード好きの少年 | Card-Loving Boy |
| 自称芸術家のミケル | Michael the Self-Styled Artist |
| デネロ | Denero |
| ペネロ | Penero |
| ベネ子 | Beneko |
| ゼネ子 | Zeneko |
| ゲネ子 | Geneko |
| デネ子 | Deneko |
| ペネ子 | Peneko |
| 主人 | Proprietor |
| マスターファントム | Master Phantom |
| ディフェンスファントム | Defense Phantom |
| ストロングファントム | Strong Phantom |
| レアファントム | Rare Phantom |
| ダークファントム | Dark Phantom |
| 謎の声 | Mysterious Voice |
| ハーデス | Hades |
| 砲撃手 | Gunner |
| ダハーカ | Dahaka |
| 黒魔道士 | Black Mage |
| ヒッポ | Hippo |
| 衛兵 | Sentry |
| 通りすがりの男 | Passerby |
| 使用人のマルコ | Marco the Servant |
| カードゲーム受付人 | Card Game Receptionist |
| 少年 | Young Boy |
| 司祭 | Priest |
| 男性 | Gentleman |
| ガッツ | Guts |
| リサ | Lisa |
| お店の娘 | Shop Girl |
| 門番 | Gatekeeper |
| 経験の長い技師 | Veteran Engineer |
| 新人技師 | New Engineer |
| 係員 | Attendant |
| 見張りの兵士 | Soldier on Watch |
| サボり中の兵士 | Slacking Soldier |
| ブルメシア兵ドイル | Burmecian Soldier Doyle |
| ブルメシア兵グレイ | Burmecian Soldier Gray |
| デブチョコボ | Fat Chocobo |
| メネ | Mene |
| チョコ | Choco |
| リンドブルムから来た住人 | Resident from Lindblum |
| 赤魔道士 | Red Mage |
| クルミ | Kurumi |
| モグオ | Mogo |
| 謎の仮面男 | Mysterious Masked Man |
| 黒魔道士号 | Black Mage No. |

## Items, abilities, cards and key items (`script/ff9/system.json`)

### Party
| Japanese | English |
|---|---|
| ジタン | Zidane |
| ビビ | Vivi |
| ダガー | Dagger |
| スタイナー | Steiner |
| フライヤ | Freya |
| クイナ | Quina |
| エーコ | Eiko |
| サラマンダー | Salamander |
| シナ | Cina |
| マーカス | Marcus |
| ブランク | Blank |
| ベアトリクス | Beatrix |

### Items and equipment
| Japanese | English |
|---|---|
| とんかち | Hammer |
| ダガー | Dagger |
| メイジマッシャー | Mage Masher |
| ミスリルダガー | Mythril Dagger |
| グラディウス | Gladius |
| ゾーリンシェイプ | Zorlin Shape |
| オリハルコン | Orichalcum |
| バタフライソード | Butterfly Sword |
| オーガニクス | Organix |
| エクスプローダ | Exploda |
| ルーントゥース | Rune Tooth |
| エンジェルブレス | Angel Bless |
| サルガタナス | Sargatanas |
| マサムネ | Masamune |
| ザ・タワー | The Tower |
| アルテマウエポン | Ultima Weapon |
| ブロードソード | Broadsword |
| アイアンソード | Iron Sword |
| ミスリルソード | Mythril Sword |
| ブラッドソード | Blood Sword |
| アイスブランド | Ice Brand |
| さんごの剣 | Coral Sword |
| ダイヤソード | Diamond Sword |
| フレイムタン | Flametongue |
| ルーンブレイド | Rune Blade |
| ディフェンダー | Defender |
| セイブザクイーン | Save the Queen |
| アルテマソード | Ultima Sword |
| エクスカリバー | Excalibur |
| ラグナロク | Ragnarok |
| エクスカリバーⅡ | Excalibur II |
| ジャベリン | Javelin |
| ミスリルスピア | Mythril Spear |
| パルチザン | Partisan |
| アイスランス | Ice Lance |
| トライデント | Trident |
| ヘヴィランス | Heavy Lance |
| オベリスク | Obelisk |
| ホーリーランス | Holy Lance |
| ランスオブカイン | Lance of Kain |
| 竜の髭 | Dragon Whisker |
| 猫の爪 | Cat Claws |
| ポイズンナックル | Poison Knuckles |
| ミスリルクロー | Mythril Claws |
| シザーズファング | Scissor Fangs |
| ドラゴンクロー | Dragon Claws |
| タイガーファング | Tiger Fangs |
| アベンジャー | Avenger |
| カイザーナックル | Kaiser Knuckles |
| デュエルクロー | Duel Claws |
| ルーンの爪 | Rune Claws |
| エアラケット | Air Racket |
| マルチナラケット | Multina Racket |
| 魔法のラケット | Magic Racket |
| ミスリルラケット | Mythril Racket |
| 司祭のラケット | Priest's Racket |
| ねこの手ラケット | Cat's Paw Racket |
| ロッド | Rod |
| ミスリルロッド | Mythril Rod |
| 星くずのロッド | Stardust Rod |
| いやしのロッド | Healing Rod |
| アスラのロッド | Asura's Rod |
| ウィザードロッド | Wizard Rod |
| 鯨の髭 | Whale Whisker |
| ゴーレムのふえ | Golem's Flute |
| ラミアのふえ | Lamia's Flute |
| 妖精のファイフ | Fairy Fife |
| ヒューメルーン | Hamelin |
| セイレーンのふえ | Siren's Flute |
| 天使のふえ | Angel Flute |
| 魔道士のつえ | Mage's Staff |
| 炎のつえ | Flame Staff |
| 氷のつえ | Ice Staff |
| 雷のつえ | Lightning Staff |
| オークスタッフ | Oak Staff |
| サイプレスパイル | Cypress Pile |
| 八角棒 | Octagon Staff |
| 魔導師のつえ | Sorcerer's Staff |
| メイスオブゼウス | Mace of Zeus |
| フォーク | Fork |
| ニードルフォーク | Needle Fork |
| ミスリルフォーク | Mythril Fork |
| 銀のフォーク | Silver Fork |
| ビストロフォーク | Bistro Fork |
| ガストロフォーク | Gastro Fork |
| 円月輪 | Full Moon Ring |
| ライジングサン | Rising Sun |
| ウイングエッジ | Wing Edge |
| リスト | Wrist |
| 皮のリスト | Leather Wrist |
| ガラスの腕輪 | Glass Armlet |
| ボーンリスト | Bone Wrist |
| ミスリルの腕輪 | Mythril Armlet |
| 魔法の腕輪 | Magic Armlet |
| キマイラの腕輪 | Chimera Armlet |
| エゴイストの腕輪 | Egoist's Armlet |
| ンカイの腕輪 | N'Kai Armlet |
| ヒスイの腕輪 | Jade Armlet |
| 盗賊のこて | Thief's Gauntlets |
| ドラゴンリスト | Dragon Wrist |
| パワーリスト | Power Wrist |
| ブレイサー | Bracer |
| ブロンズのこて | Bronze Gauntlets |
| エスカッション | Escutcheon |
| ミスリルのこて | Mythril Gauntlets |
| 雷神のこて | Thunder God's Gauntlets |
| ダイヤのこて | Diamond Gauntlets |
| ベネチアシールド | Venetia Shield |
| まもりのこて | Guardian Gauntlets |
| 源氏のこて | Genji Gauntlets |
| イージスのこて | Aegis Gauntlets |
| ガントレット | Gauntlets |
| 皮の帽子 | Leather Hat |
| むぎわら帽子 | Straw Hat |
| 羽根付き帽子 | Feathered Hat |
| とんがり帽子 | Pointed Hat |
| ヘッドギア | Headgear |
| 三角帽子 | Tricorne |
| バンダナ | Bandana |
| 魔術師の帽子 | Magus Hat |
| ラミアのティアラ | Lamia's Tiara |
| みこしかつぎ帽子 | Shrine-Bearer's Hat |
| ねじりはちまき | Twisted Headband |
| チャクラバンド | Chakra Band |
| ダルクハット | D'Arc Hat |
| グリーンベレー | Green Beret |
| 黒頭巾 | Black Hood |
| レッドキャップ | Red Cap |
| 金の髪飾り | Golden Hairpin |
| ヒュプノクラウン | Hypno Crown |
| 閃光魔帽 | Flashing Mage Hat |
| アダマン帽 | Adaman Hat |
| シーフの帽子 | Thief's Hat |
| 司祭の帽子 | Priest's Hat |
| 黄金のスカラー | Golden Skullcap |
| サークレット | Circlet |
| ラバーヘルム | Rubber Helm |
| ブロンズヘルム | Bronze Helm |
| アイアンヘルム | Iron Helm |
| バルビュータ | Barbuta |
| ミスリルヘルム | Mythril Helm |
| ゴールドヘルム | Gold Helm |
| クロスヘルム | Cross Helm |
| ダイヤヘルム | Diamond Helm |
| プラチナヘルム | Platinum Helm |
| カエサルヘルム | Caesar Helm |
| 源氏の兜 | Genji Helm |
| グランドヘルム | Grand Helm |
| アロハシャツ | Aloha Shirt |
| 皮の服 | Leather Clothes |
| シルクの服 | Silk Clothes |
| レザープレイト | Leather Plate |
| ブロンズの胸当て | Bronze Breastplate |
| チェインプレイト | Chain Plate |
| ミスリルベスト | Mythril Vest |
| アダマンベスト | Adaman Vest |
| 魔術師の服 | Magus Clothes |
| サバイバルベスト | Survival Vest |
| ブリガンダイン | Brigandine |
| 柔術道着 | Judo Uniform |
| 力だすき | Power Sash |
| 大地の衣 | Earth Garb |
| 魔人の胸当て | Fiend's Breastplate |
| ミネルバビスチェ | Minerva Bustier |
| 忍びの衣 | Shinobi Garb |
| 黒装束 | Black Garb |
| ラバーコンシャス | Rubber Conscious |
| ブレイブスーツ | Brave Suit |
| もめんのローブ | Cotton Robe |
| シルクのローブ | Silk Robe |
| 魔術師のローブ | Magus Robe |
| 飽食のローブ | Glutton's Robe |
| 白のローブ | White Robe |
| 黒のローブ | Black Robe |
| 光のローブ | Robe of Light |
| ローブオブロード | Robe of Lords |
| ブリキの鎧 | Tin Armor |
| ブロンズアーマー | Bronze Armor |
| リネンキュラッサ | Linen Cuirass |
| チェインメイル | Chain Mail |
| ミスリルアーマー | Mythril Armor |
| プレイトメイル | Plate Mail |
| ゴールドアーマー | Gold Armor |
| シールドアーマー | Shield Armor |
| デモンズメイル | Demon's Mail |
| ダイヤアーマー | Diamond Armor |
| プラチナアーマー | Platinum Armor |
| キャラビニエール | Carabiniere |
| ドラゴンメイル | Dragon Mail |
| 源氏の鎧 | Genji Armor |
| マクシミリアン | Maximilian |
| グランドアーマー | Grand Armor |
| デザートブーツ | Desert Boots |
| 魔術師のくつ | Magus Shoes |
| ゲルミナスブーツ | Germinas Boots |
| サンダル | Sandals |
| フェザーブーツ | Feather Boots |
| バトルブーツ | Battle Boots |
| エルメスのくつ | Hermes Shoes |
| アンクレット | Anklet |
| パワーベルト | Power Belt |
| 黒帯 | Black Belt |
| ガラスのバックル | Glass Buckle |
| マダインの指輪 | Madain Ring |
| ロゼッタの指輪 | Rosetta Ring |
| リフレクトリング | Reflect Ring |
| さんごの指輪 | Coral Ring |
| プロミストリング | Promist Ring |
| 転生の指輪 | Ring of Rebirth |
| まもりの指輪 | Guardian Ring |
| ふゆう石のかけら | Floating Stone Shard |
| ふゆう石 | Floating Stone |
| 黄色いスカーフ | Yellow Scarf |
| 金のチョーカー | Gold Choker |
| 妖精のピアス | Fairy Studs |
| 天使のイヤリング | Angel Earrings |
| パールルージュ | Pearl Rouge |
| プルメリアブレス | Plumeria Bracelet |
| カチューシャ | Hair Band |
| バレッタ | Barrette |
| イクステンション | Extension |
| リボン | Ribbon |
| おとめのいのり | Maiden's Prayer |
| いにしえのかおり | Ancient Aroma |
| ガーネット | Garnet |
| アメジスト | Amethyst |
| アクアマリン | Aquamarine |
| ダイヤモンド | Diamond |
| エメラルド | Emerald |
| ムーンストーン | Moonstone |
| ルビー | Ruby |
| ペリドット | Peridot |
| サファイア | Sapphire |
| オパール | Opal |
| トパーズ | Topaz |
| ラピスラズリ | Lapis Lazuli |
| ポーション | Potion |
| ハイポーション | Hi-Potion |
| エーテル | Ether |
| エリクサー | Elixir |
| フェニックスの尾 | Phoenix Down |
| やまびこ草 | Echo Grass |
| 金の針 | Gold Needle |
| 毒消し | Antidote |
| 目薬 | Eye Drops |
| おふだ | Paper Talisman |
| ワクチン | Vaccine |
| 万能薬 | Panacea |
| 迷惑チン | Nuisance Vaccine |
| フェニックスの羽 | Phoenix Feather |
| ダークマター | Dark Matter |
| ギサールの野菜 | Gysahl Greens |
| デッドペッパー | Dead Pepper |
| テント | Tent |
| 原石 | Ore |
| あき255 | Empty 255 |

### Key items
| Japanese | English |
|---|---|
| 銀のペンダント | Silver Pendant |
| 追憶のイヤリング | Earring of Remembrance |
| 天竜の爪 | Sky Dragon Claw |
| 砂漠の星 | Desert Star |
| おしばいのチケット | Play Ticket |
| ブランクの解毒剤 | Blank's Antidote |
| 霧の大陸マップ | Mist Continent Map |
| ワールドマップ | World Map |
| モーグリのたてぶえ | Moogle Pipe |
| クポの実 | Kupo Nut |
| ギザマルークのベル | Gizamaluke Bell |
| ホーリーベル | Holy Bell |
| プロテガベル | Protega Bell |
| ゲートパス | Gate Pass |
| 白金の針 | Platinum Needle |
| ふしぎな薬 | Mysterious Medicine |
| きれいな薬 | Beautiful Medicine |
| あやしい薬 | Suspicious Medicine |
| グルグストーン | Gurgu Stone |
| 大地の鏡 | Mirror of Earth |
| 水面の鏡 | Mirror of Water |
| 猛火の鏡 | Mirror of Flame |
| 突風の鏡 | Mirror of Gales |
| キング・オブ・ナワトビ | King of Jump Rope |
| アスリート・クイーン | Athlete Queen |
| 村長のカギ | Village Chief's Key |
| モッカ・コーヒー | Mocca Coffee |
| キリマン・コーヒー | Kiliman Coffee |
| ブルマン・コーヒー | Burman Coffee |
| ハンターのしょうごう | Hunter's Title |
| ミニブラネ | Mini-Brahne |
| ミニシド | Mini-Cid |
| ミニブルメシア | Mini-Burmecia |
| スターのサイン | Star's Autograph |
| モーグリのきぐるみ | Moogle Costume |
| グリフォンハート | Gryphon Heart |
| ドーガの魔導器 | Doga's Arcane Vessel |
| ウネの夢幻鏡 | Unne's Dream Mirror |
| ネズミのしっぽ | Rat's Tail |
| 魔法の指先 | Magic Fingertip |
| 赤色の石板 | Red Stone Tablet |
| 青色の石板 | Blue Stone Tablet |
| 黄色の石板 | Yellow Stone Tablet |
| 緑色の石板 | Green Stone Tablet |
| 星宮アリエス | House of Aries |
| 星宮タウロス | House of Taurus |
| 星宮ジェミニ | House of Gemini |
| 星宮キャンサー | House of Cancer |
| 星宮レオ | House of Leo |
| 星宮ヴァルゴ | House of Virgo |
| 星宮リーブラ | House of Libra |
| 星宮スコーピオ | House of Scorpio |
| 星宮サジタリウス | House of Sagittarius |
| 星宮カプリコーン | House of Capricorn |
| 星宮アクエリアス | House of Aquarius |
| 星宮パイシーズ | House of Pisces |
| 星宮オフィユカス | House of Ophiuchus |
| チョコグラフのかけら | Chocograph Piece |
| ランクSのあかし | Proof of Rank S |
| すべすべオイル | Silky-Smooth Oil |
| こうりゃくぼん | Strategy Guide |
| 大事ではないもの | Not a Key Item |

### Action abilities
| Japanese | English |
|---|---|
| あき | Empty |
| ケアル | Cure |
| ケアルラ | Cura |
| ケアルガ | Curaga |
| リジェネ | Regen |
| レイズ | Raise |
| アレイズ | Arise |
| ライブラ | Libra |
| ポイゾナ | Poisona |
| ストナ | Stona |
| エスナ | Esuna |
| シェル | Shell |
| プロテス | Protect |
| ヘイスト | Haste |
| サイレス | Silence |
| ミニマム | Minimum |
| リフレク | Reflect |
| コンフュ | Confuse |
| バーサク | Berserk |
| ブライン | Blind |
| レビテト | Levitate |
| デスペル | Dispel |
| フェイス | Faith |
| ジュエル | Jewel |
| ホーリー | Holy |
| ファイア | Fire |
| ファイラ | Fira |
| ファイガ | Firaga |
| スリプル | Sleep |
| ブリザド | Blizzard |
| ブリザラ | Blizzara |
| ブリザガ | Blizzaga |
| スロウ | Slow |
| サンダー | Thunder |
| サンダラ | Thundara |
| サンダガ | Thundaga |
| ストップ | Stop |
| ポイズン | Poison |
| バイオ | Bio |
| アスピル | Aspir |
| ドレイン | Drain |
| グラビデ | Gravide |
| コメット | Comet |
| デス | Death |
| ブレイク | Break |
| ウォータ | Water |
| メテオ | Meteor |
| フレア | Flare |
| ジハード | Jihad |
| シヴァ | Shiva |
| イフリート | Ifrit |
| ラムウ | Ramuh |
| アトモス | Atomos |
| オーディン | Odin |
| リヴァイアサン | Leviathan |
| バハムート | Bahamut |
| アーク | Ark |
| フェンリル | Fenrir |
| カーバンクル | Carbuncle |
| フェニックス | Phoenix |
| 転生の炎 | Flames of Rebirth |
| マディーン | Madeen |
| ゴブリンパンチ | Goblin Punch |
| レベル5デス | Level 5 Death |
| レベル4ホーリー | Level 4 Holy |
| レベル3デフレス | Level 3 Defless |
| 死の宣告 | Death Sentence |
| 死のルーレット | Roulette of Death |
| アクアブレス | Aqua Breath |
| マイティーガード | Mighty Guard |
| マトラマジック | Matra Magic |
| くさい息 | Stinky Breath |
| リミットグローヴ | Limit Glove |
| はりせんぼん | Thousand Needles |
| パンプキンヘッド | Pumpkin Head |
| 夜 | Night |
| ツイスター | Twister |
| アースシェイク | Earth Shake |
| 天使のおやつ | Angel's Snack |
| カエルおとし | Frog Drop |
| ホワイトウィンド | White Wind |
| バニシュ | Vanish |
| ブレイズ | Blaze |
| マスタードボム | Mustard Bomb |
| マジックハンマー | Magic Hammer |
| リレイズ | Reraise |
| とんずら | Skedaddle |
| みやぶる | See Through |
| あれはなんだ | What's That? |
| 刀魂放気 | Blade Soul Release |
| めいわくをかける | Be a Nuisance |
| ライフデジョン | Life Dejon |
| リーチセブン | Lucky Seven |
| 盗賊のあかし | Mark of a Thief |
| フリーエナジー | Free Energy |
| タイダルフレイム | Tidal Flame |
| スクープアウト | Scoop Out |
| シフトブレイク | Shift Break |
| ストラサークル5 | Stellar Circle 5 |
| ミールツイスター | Meal Twister |
| ソリューション9 | Solution 9 |
| グランドリーサル | Grand Lethal |
| 竜剣 | Dragon Sword |
| レーゼの風 | Reise's Wind |
| ドラゴンブレス | Dragon Breath |
| ホワイトドロー | White Draw |
| ルナ | Luna |
| 六竜 | Six Dragons |
| 桜華狂咲 | Cherry Blossom Frenzy |
| 竜の紋章 | Dragon's Crest |
| チャクラ | Chakra |
| ぜになげ | Coin Toss |
| 雑魚ちらし | Small Fry Sweep |
| オーラ | Aura |
| 呪い | Curse |
| 蘇生 | Resuscitate |
| グラビデ拳 | Gravide Fist |
| 秘孔拳 | Pressure Point Fist |
| グラビガ拳 | Graviga Fist |
| 暗黒剣 | Sword of Darkness |
| サガク剣 | Difference Sword |
| いあいぬき | Iai Draw |
| パワーブレイク | Power Break |
| アーマーブレイク | Armor Break |
| メンタルブレイク | Mental Break |
| マジックブレイク | Magic Break |
| 突撃 | Charge |
| 雷鳴剣 | Thunderclap Sword |
| ストックブレイク | Stock Break |
| クライムハザード | Climhazzard |
| ショック | Shock |
| ダイヤモンドダスト | Diamond Dust |
| 地獄の火炎 | Hellfire |
| 裁きの雷 | Judgment Bolt |
| ワームホール | Wormhole |
| 斬鉄剣 | Zantetsuken |
| 大海嘯 | Tsunami |
| メガフレア | Megaflare |
| 暗黒の運命 | Dark Destiny |
| なし | None |
| ジャンプ | Jump |
| ファイダ | Fida |
| メデオ | Medeo |
| ポーリー | Pholy |
| たたかう | Fight |
| ぬすむ | Steal |
| 防御 | Guard |
| にげる | Run |
| ぶんどる | Mug |
| チェンジ | Change |
| たべる | Eat |
| 調理 | Cook |
| ヤリ | Spear |
| テラホーミング | Terra Homing |
| ためる | Charge Up |
| 投げる | Throw |

### Support abilities
| Japanese | English |
|---|---|
| いつでもリフレク | Always Reflect |
| いつでもレビテト | Always Levitate |
| いつでもヘイスト | Always Haste |
| いつでもリジェネ | Always Regen |
| おまじない | Lucky Charm |
| HP10%アップ | HP +10% |
| HP20%アップ | HP +20% |
| MP10%アップ | MP +10% |
| MP20%アップ | MP +20% |
| 与一の心 | Heart of Yoichi |
| まどろみの術 | Art of Dozing |
| 忍者の教え | Ninja's Teachings |
| MP消費攻撃 | MP Attack |
| バードキラー | Bird Killer |
| ムシキラー | Bug Killer |
| ストーンキラー | Stone Killer |
| アンデッドキラー | Undead Killer |
| ドラゴンキラー | Dragon Killer |
| デビルキラー | Devil Killer |
| ビーストキラー | Beast Killer |
| マンイーター | Man Eater |
| ハイジャンプ | High Jump |
| 目利きの手触り | Connoisseur's Touch |
| ギルもぬすむ | Steal Gil Too |
| いやしの | Healing Hands |
| 追加効果発動 | Trigger Added Effects |
| ギャンブル防御 | Gamble Defense |
| 薬剤師の免許 | Pharmacist's License |
| マカロフ投法 | Makarov Pitch |
| 反射区熟知 | Reflex Zone Mastery |
| リフレク貫通 | Reflect Piercing |
| リフレク倍返し | Reflect x2 |
| 魔法無属性化 | Non-Elemental Magic |
| 精神統一 | Mental Focus |
| 消費MP半減 | Half MP Cost |
| 満月の心得 | Way of the Full Moon |
| カウンター | Counter |
| かばう | Cover |
| 女の子をかばう | Cover Girls |
| 目には目を | Eye for an Eye |
| 熱せず冷ませず | Neither Hot nor Cold |
| 警戒 | Vigilance |
| 先制攻撃率アップ | First Strike Up |
| レベルアップ | Level Up |
| アビリティアップ | Ability Up |
| 取得ギルアップ | Gil Up |
| 逃げてもギル | Gil for Running |
| モグのおまもり | Mog's Charm |
| 眠らずの術 | Art of Wakefulness |
| 毒味の術 | Art of Poison Tasting |
| 暗闇回避の術 | Art of Clear Sight |
| 沈黙回避の術 | Art of Clear Voice |
| 瀕死HP回復 | Near-Death HP Recovery |
| 固まらずの術 | Art of Suppleness |
| 魔法返し | Return Magic |
| 使用MP吸収 | Absorb Used MP |
| オートポーション | Auto-Potion |
| 止まらずの術 | Art of Ceaselessness |
| 混乱回避の術 | Art of Clear Mind |
| おうえん | Cheer |
| 斬鉄ダメージ | Zantetsu Damage |
| ぶんどる | Mug |
| 盗賊の極意 | Secrets of Thievery |
| あき | Empty |

### Battle commands
| Japanese | English |
|---|---|
| たたかう | Fight |
| ぬすむ | Steal |
| ジャンプ | Jump |
| 防御 | Guard |
| にげる | Run |
| FB | FB |
| チェンジ | Change |
| たべる | Eat |
| 調理 | Cook |
| あき | Empty |
| ためる | Charge Up |
| アイテム | Item |
| なげる | Throw |
| 召喚 | Summon |
| 白魔法 | White Magic |
| 幻獣 | Phantom Beast |
| W白魔法 | Dbl. White Magic |
| 黒魔法 | Black Magic |
| W黒魔法 | Dbl. Black Magic |
| 青魔法 | Blue Magic |
| 秘技 | Secret Skill |
| 裏技 | Hidden Skill |
| 竜技 | Dragon Skill |
| 奥義 | Arcana |
| 絶技 | Ultimate Skill |
| 剣技 | Sword Skill |
| 魔法剣 | Magic Sword |
| 聖剣技 | Holy Sword |
| 聖白魔法 | Holy White Magic |
| 魔法 | Magic |
| まほう | Spell |
| みてい | Undecided |

### Cards
| Japanese | English |
|---|---|
| ゴブリン | Goblin |
| ファング | Fang |
| スケルトン | Skeleton |
| プリン | Pudding |
| ザグナル | Zaghnal |
| リザードマン | Lizard Man |
| ゾンビ | Zombie |
| ボム | Bomb |
| アイロネート | Ironite |
| サハギン | Sahagin |
| イエティ | Yeti |
| ミミック | Mimic |
| ワイアード | Wyerd |
| マンドラゴラ | Mandragora |
| クロウラー | Crawler |
| サンドスコーピオ | Sand Scorpion |
| ニンフ | Nymph |
| サンドゴーレム | Sand Golem |
| ズー | Zu |
| ドラゴンフライ | Dragonfly |
| キャリオンワーム | Carrion Worm |
| ケルベロス | Cerberus |
| アントリオン | Antlion |
| サボテンダー | Sabotender |
| いただきキャット | Gimme Cat |
| ラグタイムマウス | Ragtime Mouse |
| ヘッジホッグパイ | Hedgehog Pie |
| ラルヴァイマーゴ | Larva Imago |
| オチュー | Ochu |
| トロール | Troll |
| ブレイザビートル | Blazer Beetle |
| スケアモンスター | Scare Monster |
| ゼムゼレット | Zemzelett |
| ストローパー | Stroper |
| ダンタリアン | Dantalian |
| グランドドラゴン | Grand Dragon |
| フェザーサークル | Feather Circle |
| ヘクトアイズ | Hecteyes |
| オーガ | Ogre |
| アームストロング | Armstrong |
| アッシュ | Ash |
| レイス | Wraith |
| ガーゴイル | Gargoyle |
| ヴェパル | Vepar |
| グリムロック | Grimlock |
| トンベリ | Tonberry |
| アーリマン | Ahriman |
| ガルーダ | Garuda |
| モルボル | Morbol |
| ムーバー | Mover |
| アバドン | Abaddon |
| ベヒーモス | Behemoth |
| てつきょじん | Iron Giant |
| 神竜 | Shinryu |
| オズマ | Ozma |
| ハーデス | Hades |
| ホーリー | Holy |
| メテオ | Meteor |
| フレア | Flare |
| シヴァ | Shiva |
| イフリート | Ifrit |
| ラムウ | Ramuh |
| アトモス | Atomos |
| オーディン | Odin |
| リヴァイアサン | Leviathan |
| バハムート | Bahamut |
| アーク | Ark |
| フェンリル | Fenrir |
| マディーン | Madeen |
| アレクサンダー | Alexander |
| エクスカリバーⅡ | Excalibur II |
| アルテマウエポン | Ultima Weapon |
| マサムネ | Masamune |
| エリクサー | Elixir |
| ダークマター | Dark Matter |
| リボン | Ribbon |
| ねこの手ラケット | Cat's Paw Racket |
| セイブザクイーン | Save the Queen |
| げんじ | Genji |
| ミスリルソード | Mythril Sword |
| ブルーナルシス | Blue Narcissus |
| ヒルダガルデ3号 | Hilda Garde 3 |
| インビンシブル | Invincible |
| カーゴシップ | Cargo Ship |
| ヒルダガルデ1号 | Hilda Garde 1 |
| レッドローズ | Red Rose |
| 劇場艇 | Theater Ship |
| ヴィルトガンス | Wildgans |
| チョコボ | Chocobo |
| デブチョコボ | Fat Chocobo |
| モグ | Mog |
| カエル | Frog |
| ブリムシ | Buri Bug |
| アレクサンドリア | Alexandria |
| リンドブルム | Lindblum |
| ふたつの月 | Twin Moons |
| ガルガント | Gargant |
| ネミングウェイ | Namingway |
| ボコ | Boko |
| ひくうてい | Airship |

### Summoned beasts
| Japanese | English |
|---|---|
| 剣 | Sword |
| 重力物体199 | Gravitational Object 199 |
| 千年の風化 | Millennial Decay |
| 大地の怒り | Wrath of the Earth |
| ルビーの光 | Ruby Light |
| エメラルドの光 | Emerald Light |
| しんじゅの光 | Pearl Light |
| ダイヤのかがやき | Diamond Glow |

### Chocograph names
| Japanese | English |
|---|---|
| チョコグラフ | Chocograph |
| えらぶ | Choose |
| やめる | Cancel |
| 現在までに手に入れた、 チョコグラフを選びます。 | Choose from the Chocographs you have obtained so far. |
| 現在、設定されている チョコグラフをやめます。 | Cancel the Chocograph that is now set. |
| アビリティがたりないクポ! | /Not enough ability, kupo! |
| 所持マップ数: | Maps owned: |
| 発見した宝数: | Treasures found: |
| アビリティ | Ability |
| 川のほとり | Riverside |
| 山のはざま | Between Mountains |
| みかいの地 | Unexplored Land |
| やすらぎの浜 | Beach of Peace |
| 枯れた砂浜 | Withered Beach |
| いてつく大地 | Freezing Land |
| 忘れられた浅瀬 | Forgotten Shallows |
| 遠くの浅瀬 | Distant Shallows |
| 枯れ果てゆく浅瀬 | Dying Shallows |
| ふかんの浅瀬 | Overlook Shallows |
| 小さな浜辺 | Small Seashore |
| 夜あけの浅瀬 | Dawn Shallows |
| 閉ざされた森 | Sealed Forest |
| 緑の高原 | Green Plateau |
| 夕ぐれの高原 | Dusk Plateau |
| 忘れられた高原 | Forgotten Plateau |
| 夕ぐれの海原 | Dusk Ocean |
| 海 | Sea |
| 冷たい入り江 | Cold Inlet |
| 霧の近海 | Misty Sea |
| 外側の島 | Outer Island |
| 外側の島2 | Outer Island 2 |
| せいれいの島 | Spirit Island |
| 忘れられた島 | Forgotten Island |
| これを見つけられないようじゃ 先がおもいやられるクポ… | If you can't find this one, I worry about your future, kupo... |
| いつもは行かないようなところ をせめてみるといいクポ | Try places you don't normally go, kupo. |
| しばらくはそっと しておくのもありクポ | You could always leave it alone for a while, kupo. |
| チョコボのよび出し方は もうわかってるクポ? | Do you know how to call a chocobo by now, kupo? |
| 『霧の大陸』以外の大陸にも お宝は眠ってるクポ! | Treasure sleeps on continents other than the 'Mist Continent', too, kupo! |
| チョコボ以外にも利用できる のりものはあるクポ | There are other things to ride besides chocobos, kupo. |
| お宝はいつも地上にあるとは かぎらないクポ | Treasure isn't always on land, kupo. |
| チョコボがじゅうぶん成長して いないと遠くかんじるクポ | It'll feel far away until your chocobo has grown enough, kupo. |
| 小さな砂浜から さがしに出ていくクポ | Set out from a small sandy beach to look for it, kupo. |
| ボタンで視点を変えて みるといいクポ | Try changing your view with the button, kupo. |
| な～んにも無いとこだけど お気に入りの場所クポ～ | There's nothing there at aaall, but it's my favorite place, kupo~. |
| お金持ちが たくさんいる街クポ～ | It's a town with lots of rich people, kupo~. |
| かなり高い山を こえなきゃならないクポ | You'll have to cross some pretty high mountains, kupo. |
| 高原とは高いところにある 草原のことクポ | A plateau is a grassy plain on high ground, kupo. |
| 『忘れ去られた大陸』には いつも夕方の場所があるクポ | On the 'Forgotten Continent' there's a place where it's always evening, kupo. |
| 枯れ果てた高原が 目じるしクポ | The withered plateau is your landmark, kupo. |
| 海をくまなく突付くクポ! | Peck every corner of the sea, kupo! |
| 近くでチョコボを よび出せるクポ | You can call a chocobo nearby, kupo. |
| まったくこんなとこに 誰が隠すクポかね～ | Who on earth would hide it in a place like this, kupo~? |
| とにかく根気よく 突くクポ!突くクポ!突くクポ! | Just be patient and peck, kupo! Peck, kupo! Peck, kupo! |
| ふりおとされたらと おもうとぞっとするクポ～ | I shudder to think of getting thrown off, kupo~. |
| 海からは近づけそうに 無いクポ… | It doesn't look like you can get near it from the sea, kupo... |
| これまでいけなかった場所 をあたってみるクポ! | Try the places you couldn't go before, kupo! |
| ここまでやってきたんだから わかるはずクポ! | You've made it this far, so you should know, kupo! |
| 海へとそそがれる『川』の　　 まわりがどうもあやしいクポ… | It looks awfully suspicious around the 'river' that pours into the sea, kupo... |
| 『霧の大陸』の南西にある、　 海に面した山々のあいまに　　 にたような場所があるクポ | There's a place that looks like this between the mountains facing the sea in the southwest of the 'Mist Continent', kupo. |
| 『川』らしきものが見えるクポ 大体のけんとうはつくかもしれ ないけど、あまりなじみの無い 場所のような気がするクポ | I see something like a 'river', kupo. You might have a rough idea where it is, but I get the feeling it's not a place you know very well, kupo. |
| 『風』のふきあれる街の近くで 同じような海岸を見かけたこと があるクポ | I've seen a coast just like this near the town where the 'wind' blows wild, kupo. |
| 大きな枯れ果てた森のひろがる 場所の近くに、そっくりな海岸 があったけど、もしかしたら　 そこかもしれないクポ | There was a coast just like this near a place with a big withered forest. Maybe that's the spot, kupo. |
| 見たところかなりさむそうな　 ところクポねぇ… | It looks like a pretty cold place, kupo... |
| こおるように冷たい水と　　　 たわむれるのはいかがクポ? | How about frolicking in ice-cold water, kupo? |
| 長～くつづく浅瀬が　　　　　 どこかにあるというウワサを　 きいたことあるけど、それと　 かんけいあるかもしれないクポ | I've heard a rumor that there's a looong stretch of shallows somewhere. It might have something to do with that, kupo. |
| 『外側の大陸』の南にある　　 半島の近くにお宝が沈められて いるというはなしをきいたこと があるクポ | I've heard that treasure was sunk near the peninsula in the south of the 'Outer Continent', kupo. |
| 『霧の大陸』のまわりには　　 たくさんの小島がありすぎて　 どれも見分けがつかないクポ! | There are too many little islands around the 'Mist Continent'. I can't tell any of them apart, kupo! |
| 小島のビーチで、リゾートには もってこいの場所クポ | It's a beach on a little island, just perfect for a resort, kupo. |
| 『夜』の終らない街が　　　　 近くにあるクポ… | There's a town nearby where the 'night' never ends, kupo... |
| つらなる山脈のまじわる場所、 そこに閉ざされた『森』は　　 あるクポ! | Where the mountain ranges meet, that's where the sealed 'forest' is, kupo! |
| ひくいところばかりではなく、 『高原』にもお宝が眠っている 可能性はじゅうぶんあるクポ | There's every chance that treasure sleeps on the 'plateaus', too, and not just in low places, kupo. |
| 『夕やけ』にそまった大地が　 目頭を熱くしてやまないクポ! | The land dyed by the 'sunset' always brings tears to my eyes, kupo! |
| 長ほそくのびた『半島』が　　 なんとな～くその場所を　　　 ほのめかしているクポ… | That long, thin 'peninsula' sort of hints at the place, kupo... |
| 浅いところばかりでなく、　　 ふかい海にも隠されているに　 ちがいないクポ | It must be hidden in the deep sea, too, and not just in shallow places, kupo. |
| よ～く見ると　　　　　　　　 浅瀬がすこしあるクポ! | If you look verrry closely, there are some shallows, kupo! |
| 複雑な入り江になっているクポ それにしても水が冷たそうな　 ところクポ… | It's a complicated inlet, kupo. But the water sure looks cold there, kupo... |
| 『霧の大陸』の北東の近海に　 小さな島がいくつかあるけれど あのあたりに沈んでいるのかも しれないクポ | There are a few small islands in the sea northeast of the 'Mist Continent'. It might have sunk somewhere around there, kupo. |
| あまり大きな島ではないクポ | It's not a very big island, kupo. |
| どうやら近くに『砂漠』が　　 あるクポ～ | It looks like there's a 'desert' nearby, kupo~. |
| 島のまん中に山が見えるクポ | I see a mountain in the middle of the island, kupo. |
| 変な形をした島クポ～ | It's a funny-shaped island, kupo~. |

### Config
| Japanese | English |
|---|---|
| ボタンで終了 | button to exit |
| サウンドモードの設定をします。 で設定をきりかえられます。 | Sets the sound mode./Use to switch the setting. |
| コントローラのボタン設定をします。 で設定をきりかえられます。 『カスタム』を選んでボタンをおすと、 ボタンのわりふりを設定する画面にうつります。 | Sets the controller buttons./Use to switch the setting./Choose 'Custom' and press the button to go to the screen for assigning buttons. |
| バトル中のカーソル記憶の設定をします。 で設定をきりかえられます。 『きおく』を選ぶとウインドウを閉じても 指カーソルの位置を記憶しています。 | Sets cursor memory in battle./Use to switch the setting./Choose 'Memory' and the finger cursor's position is remembered even when the window is closed. |
| バトル中の時間の進み方の設定をします。 で設定をきりかえられます。 『アクティブ』を選ぶとリアルタイムに 時間が進みます。 | Sets how time passes in battle./Use to switch the setting./Choose 'Active' and time passes in real time. |
| バトル中のカメラの動き方を設定します。 で設定をきりかえられます。 『こてい』を選んでもカメラが動くことが あります。 | Sets how the camera moves in battle./Use to switch the setting./The camera may move even if you choose 'Fixed'. |
| バトル中のキャラクタの操作を設定します。 で設定をきりかえられます。 『カスタム』を選んでボタンをおすと、 キャラクタの操作を2つのコントローラに わりふる画面にうつります。 | Sets who controls the characters in battle./Use to switch the setting./Choose 'Custom' and press the button to go to the screen for dividing control between two controllers. |
| フィールドマップでの通常の 移動スタイルを設定します。 で設定をきりかえられます。 フィールドマップでボタンをおして いるあいだは設定がいれかわります。 | Sets your normal way of moving on the field map./Use to switch the setting./The setting is reversed while you hold down the button on the field map. |
| バトル中の時間の進む 速さを設定します。 で3段階の速さを選べます。 | Sets how fast time passes in battle./Use to choose from 3 speeds. |
| フィールド中のメッセージのながれる 速さを設定します。 で7段階の速さを選べます。 | Sets how fast messages flow in the field./Use to choose from 7 speeds. |
| フィールドマップでHEREアイコンを 出すかどうかの設定をします。 で設定をきりかえられます。 『ON』『OFF』どちらを選んでも、 フィールドマップでボタンをおせば、 いつでもHEREアイコンを出せます。 | Sets whether the HERE icon appears on the field map./Use to switch the setting./Whether you choose 'ON' or 'OFF', the button always shows the HERE icon on the field map. |
| ウインドウカラーの設定をします。 で設定をきりかえられます。 | Sets the window color./Use to switch the setting. |
| バトル中のターゲットウインドウの設定をします。 自動できりかわります。 常に表示します。 | Sets the target window in battle./Switches automatically./Always displayed. |
| アナログコントローラのバイブレーション の設定をします。 で設定をきりかえられます。 | Sets the vibration of the analog controller./Use to switch the setting. |
| バトル決定 フィールドマップ決定/はなす/しらべる ワールドマップ決定/のりものにのる/前進 | BattleConfirm/Field MapConfirm\/Talk\/Check/World MapConfirm\/Board\/Forward |
| バトルキャンセル フィールドマップキャンセル/移動きりかえ ワールドマップのりものからおりる | BattleCancel/Field MapCancel\/Switch movement/World MapGet off |
| バトルキャラクタ変更 フィールドマップメニュー ワールドマップメニュー/のりものマップへ | BattleChange character/Field MapMenu/World MapMenu\/To vehicle map |
| バトルメニューOFF フィールドマップカードゲームよびかけ ワールドマップモーグリよびだし/後退 | BattleMenu OFF/Field MapOffer a card game/World MapCall moogle\/Back |
| バトル同時押しで逃げる フィールドマップ未使用 ワールドマップ左を見る | BattleWith : run/Field MapNot used/World MapLook left |
| バトル同時押しで逃げる フィールドマップ未使用 ワールドマップ右を見る | BattleWith : run/Field MapNot used/World MapLook right |
| バトルターゲットウインドウきりかえ フィールドマップ未使用 ワールドマップカメラ固定 | BattleSwitch target window/Field MapNot used/World MapLock camera |
| バトル未使用 フィールドマップ未使用 ワールドマップ視点きりかえ | BattleNot used/Field MapNot used/World MapSwitch view |
| キャラクタの操作を コントローラ1かコントローラ2に わりふることができます。 で設定をきりかえられます。 | Assign control of each character to controller 1 or controller 2./Use to switch the setting. |

### Main menu
| Japanese | English |
|---|---|
| アイテム | Item |
| アビリティ | Ability |
| そうび | Equip |
| ステータス | Status |
| たいけい | Order |
| カード | Card |
| コンフィグ | Config |
| セーブ | Save |
| デバッグ | Debug |
| アイテムやだいじなもの をあつかいます。 | Manage items and key items. |
| キャラクタのアクションアビリティを 使用したり、サポートアビリティを 装備したりします。 | Use a character's action abilities or equip support abilities. |
| キャラクタの装備を 変更します。 | Change a character's equipment. |
| キャラクタのつよさやおぼえた アビリティを確認できます。 | Check a character's strength and learned abilities. |
| パーティーのならぶじゅんばんや 前列/後列を変更します。 | Change the party's order and front\/back rows. |
| もっているカードを確認したり、 すてたりできます。 | Check or discard the cards you have. |
| ゲームシステムの 設定をします。 | Change the game system settings. |
| ほんばんではこのメニューはでません。 ぼうけんのしょにきおくします。 | This menu will not appear in the finished game./Record your progress in the Adventure Log. |
| ほんばんではこのメニューはでません。 デバッグモードです。 | This menu will not appear in the finished game./This is debug mode. |

### Enemies and enemy skills (`script/ff9/battle.json`)
| Japanese | English |
|---|---|
| 0へいどう | To Pos. 0 |
| 2へいどう | To Pos. 2 |
| 3へいどう | To Pos. 3 |
| 4へいどう | To Pos. 4 |
| 5へいどう | To Pos. 5 |
| 6へいどう | To Pos. 6 |
| 6本足 | Six Legs |
| ???ちょうだい | Give me ??? |
| HPいれかえ | HP Switch |
| MES | MES |
| MES0 | MES0 |
| MES1 | MES1 |
| MES2 | MES2 |
| MES3 | MES3 |
| MES6 | MES6 |
| MESたたかう0 | MES Fight 0 |
| MESたたかう1 | MES Fight 1 |
| MESなぐり1 | MES Hit 1 |
| MESなぐり2 | MES Hit 2 |
| MESよう | For MES |
| MESカウンター | MES Counter |
| MP吸収 | MP Absorb |
| WAITANIM | WAITANIM |
| HP　/ | @V HP \/ |
| を助けることは、できなかった | @V could not be saved |
| とは俺のことだ | @A is me |
| 回避ステータスノ向上ニ失敗 | FAILED TO RAISE EVASION STATUS |
| 属性攻撃ノ無効化ニ失敗 | FAILED TO NULLIFY ELEMENTAL ATTACKS |
| 防御ステータスノ向上ニ失敗 | FAILED TO RAISE DEFENSE STATUS |
| 魔力ステータスノ向上ニ失敗 | FAILED TO RAISE MAGIC POWER STATUS |
| 魔法回避ステータスノ向上ニ失敗 | FAILED TO RAISE MAGIC EVASION STATUS |
| 魔法防御ステータスノ向上ニ失敗 | FAILED TO RAISE MAGIC DEFENSE STATUS |
| ページ | Page |
| あいたっ | Yeowch |
| あとニンフにもたのむよー | And see to Nymph, too |
| あなただれ? | Who are you? |
| あなたはどなたですか? | Who might you be? |
| ありがたいことよの | I'm most grateful to you |
| ありがと | Thanks |
| あわ地獄 | Bubble Hell |
| いただきキャット | Gimme Cat |
| いばらのムチ | Thorn Whip |
| いぶくろ | Stomach |
| う、うわー | Wh-Whoa |
| うっ | Ugh |
| うなる | Growl |
| うりゃ | Uryah |
| おおきくなる | Grow |
| おことわり | No, thank you |
| おまえはだれだ? | Who are you? |
| おめーの勝ちだ、 | You win, @Z |
| おわり | End |
| かいてん | Spin |
| かたくなった | It became hard |
| かど | Corner |
| かなきり声 | Shriek |
| かにばさみ | Claw Pinch |
| かみつく | Bite |
| かめんとび | Mask Flies Off |
| きえ2 | Disappear 2 |
| きえる | Disappear |
| くさい息 | Stinky Breath |
| くちばし | Beak |
| くっ | Tch |
| くびふり | Head Shake |
| くれないのー? | You won't give me one? |
| ぐはー | Gwahhh |
| こうら防御 | Shell Guard |
| こぶし | Fist |
| こりゃ、がんばらないと・・・ | Yikes, you'd better try harder... |
| これから、かるくどうじゃ? | Shall we share a quick drink? |
| さあ、いくぜ | Here I come |
| さびたナイフ | Rusty Knife |
| しっぽ | Tail |
| しゃくりあげる | Scoop Up |
| しゃべる | Speak |
| しゅうりょう1 | End 1 |
| しゅうりょう2 | End 2 |
| しゅうりょう3 | End 3 |
| じばく | Self-Destruct |
| じゃあねー | See you |
| すまんね | Much obliged |
| そうはいかないぜ | Well, it won't be that easy |
| そうみたいね | So it seems |
| それでも攻撃しているつもりかい? | Is that supposed to be an attack? |
| たいあたり | Body Blow |
| たたかう | Fight |
| たたかう2 | Fight 2 |
| たたかう3 | Fight 3 |
| たたく | Strike |
| たつまき | Tornado |
| だが、これが終わりではない | But this is not the end |
| だが、今さら退くわけにはいかん | But I cannot back down now |
| だるまおとし | Daruma Drop |
| つなぎ | Link |
| つなぎ01 | Link 01 |
| つなぎ0から1 | Link 0 to 1 |
| つなぎ1 | Link 1 |
| つなぎ2 | Link 2 |
| つなみ | Tsunami |
| つばさ | Wing |
| てったい0 | Retreat 0 |
| てったい1 | Retreat 1 |
| とぉ | Hyah |
| とける | Melt |
| とじる | Close |
| どーもー | Thaaanks |
| なぎはらう | Mow Down |
| なぐる | Punch |
| なし | None |
| なた | Hatchet |
| なにもしない | Do nothing |
| にじ色の風 | Rainbow Wind |
| はさみ | Scissors |
| はたく | Slap |
| はたくB | Slap B |
| はたくC | Slap C |
| はつダガーなぐり | First Dagger Hit |
| はないき | Snort |
| はりせんぼん | Thousand Needles |
| ひっかく | Scratch |
| ひらいてとじる | Open and Close |
| ひらく | Open |
| ひれ | Fin |
| ぶんどる | Mug |
| ぶんまわす | Swing Around |
| へへっ、これで倒せまい | Heheh, now you'll never beat me |
| へんしん | Transform |
| ほんをとじる | Close Book |
| ほんをひらく | Open Book |
| ま、まぁ・・・いいのかなぁ・・・ | W-Well...I guess that's okay... |
| またね | See you |
| みんなのうらみ | Everybody's Grudge |
| みんな軽くなる | Everyone Gets Light |
| めぇ | Baa |
| もう16、りっぱな女です | I am 16 now, a proper woman |
| もうかんべんしてよー | Give me a break already |
| もうやっつけちゃったの? | You already beat him? |
| もっと | More |
| もっとくれー | Gimme more |
| もっとちょうだいな | More, please |
| もっとちょうだーい | Gimme mooore |
| もっとほしいよー | I want mooore |
| もっともっと吸血 | Even More Bloodsuck |
| もっと吸血 | More Bloodsuck |
| もどる | Return |
| やけどのときに、動いたら死ぬぞ | If you move while under Heat, you'll die |
| やり | Spear |
| わたしがです | I am @D |
| アイテムくれ | Gimme an item |
| アイドル2で死に | Die in Idle 2 |
| アイロネート | Ironite |
| アガレス | Agares |
| アクアブレス | Aqua Breath |
| アクソロトル | Axolotl |
| アサルトシザー | Assault Scissor |
| アスピル | Aspir |
| アダマンタイマイ | Adamantoise |
| アックスビーク | Axe Beak |
| アッシュ | Ash |
| アネモネ | Anemone |
| アバドン | Abaddon |
| アムドゥシアス | Amdusias |
| アルテマ | Ultima |
| アントリオン | Antlion |
| アーク | Ark |
| アースシェイク | Earth Shake |
| アームストロング | Armstrong |
| アーモデュラハン | Armodullahan |
| アーリマン | Ahriman |
| イエティ | Yeti |
| イエティさんにもよろしくね | Say hi to Yeti, too |
| イベントでつかう | Used in Event |
| イベント死に | Event Death |
| ウイルスけむり | Virus Smoke |
| ウイルスクランチ | Virus Crunch |
| ウイルスコンボ | Virus Combo |
| ウイルスパウダー | Virus Powder |
| ウイルスフライ | Virus Fly |
| ウイルス触手 | Virus Tentacle |
| ウイング | Wing |
| ウォータ | Water |
| ウォータガ | Waterga |
| エアロ | Aero |
| エアロブレス | Aero Breath |
| エアロラ | Aerora |
| エスケープ | Escape |
| エスナ | Esuna |
| エピタフ | Epitaph |
| エリクサーちょうだい | Give me an Elixir |
| エーテルほしいよー | I want an Ether |
| オズマ | Ozma |
| オチュー | Ochu |
| オマエ、うまいアルか? | Are you yummy? |
| オマエ、だれアルか? | Who you be? |
| オレだけだと思ってるだろ | You think I'm the only one, don't you |
| オーガ | Ogre |
| カウンター | Counter |
| カウントダウン | Countdown |
| カトブレパス | Catoblepas |
| カマ | Sickle |
| カマイタチ | Whirlwind Slash |
| カメラよう | For Camera |
| カメラ用 | For camera |
| カーズ | Curse |
| カーヴスパイダー | Carve Spider |
| ガハハハ、くすぐったいじゃねえか | Gahahaha, that just tickles |
| ガルーダ | Garuda |
| ガルーダに会った? | Have you met Garuda? |
| ガーゴイル | Gargoyle |
| ガーネット | Garnet |
| ガーネット　HP　/ | Garnet HP \/ |
| ガーランド | Garland |
| キマイラ | Chimera |
| キミ、だれなの? | Who are you? |
| キャッ | Eek |
| キャリオンワーム | Carrion Worm |
| ギガンオクトパス | Gigan Octopus |
| ギガントード | Gigantoad |
| ギザマルーク | Gizamaluke |
| クアール | Coeurl |
| クイズを読む | Read Quiz |
| クエール | Quale |
| クジャ | Kuja |
| クチバシ | Beak |
| クライムハザード | Climhazzard |
| クラーケン | Kraken |
| クラーケン右触手 | Kraken's Right Tentacle |
| クラーケン左触手 | Kraken's Left Tentacle |
| クロウラー | Crawler |
| クロー | Claw |
| クワァァァッッッ | Kwaaaaaah |
| グフッ | Guff |
| グラビデ | Gravide |
| グランドクロス | Grand Cross |
| グランドドラゴン | Grand Dragon |
| グリフォン | Gryphon |
| グリムロック | Grimlock |
| グレネード | Grenade |
| ケアル | Cure |
| ケアルガ | Curaga |
| ケアルラ | Cura |
| ケルベロス | Cerberus |
| ケーヴインプ | Cave Imp |
| コア | Core |
| コメット | Comet |
| コンフュ | Confuse |
| コールドブレス | Cold Breath |
| ゴブリン | Goblin |
| ゴブリンパンチ | Goblin Punch |
| ゴブリンメイジ | Goblin Mage |
| ゴースト | Ghost |
| ゴーレム復活 | Golem Revives |
| ゴーレーム死亡 | Golem Dies |
| サイレス | Silence |
| サイレントクロー | Silent Claw |
| サイレントスラップ | Silent Slap |
| サイレントボイス | Silent Voice |
| サハギン | Sahagin |
| サボテンダー | Sabotender |
| サンダガ | Thundaga |
| サンダラ | Thundara |
| サンダー | Thunder |
| サンダーボルト | Thunderbolt |
| サンドゴーレム | Sand Golem |
| サンドスコーピオ | Sand Scorpion |
| サンドストーム | Sandstorm |
| ザグナル | Zaghnal |
| ザ・ソウルケージ | The Soul Cage |
| シェル | Shell |
| シェルタドラゴン | Shelter Dragon |
| ショック | Shock |
| シリオン | Sealion |
| シリオン登場 | Sealion appears |
| シーカーバット | Seeker Bat |
| ジェットふん射 | Jet Blast |
| ジハード | Jihad |
| ジャバウォック | Jabberwock |
| ジャバウォックにもあげてね | Give some to Jabberwock, too |
| スクイドラーケン | Squidraken |
| スケアモンスター | Scare Monster |
| スケルトン | Skeleton |
| スティルヴ | Stilva |
| スティンギー | Stingy |
| ストックブレイク | Stock Break |
| ストップ | Stop |
| ストナ | Stona |
| ストローパー | Stroper |
| スピアー | Spear |
| スミ | Ink |
| スリプル | Sleep |
| スリプル液 | Sleep Liquid |
| スロウ | Slow |
| ズー | Zu |
| ゼネロ | Zenero |
| ゼムゼレット | Zemzelett |
| ソーン | Thorn |
| ソーンにパワー | Power to Thorn |
| ソーンにフレアパワー | Flare power to Thorn |
| ゾンビ | Zombie |
| ゾンビパウダー | Zombie Powder |
| ゾンビブレス | Zombie Breath |
| ゾーン | Zorn |
| ゾーンにパワー | Power to Zorn |
| ゾーンにメテオパワー | Meteor power to Zorn |
| タイダルウェイブ | Tidal Wave |
| ダイヤモンドちょうだい | Give me a Diamond |
| ダガーがまほう | Dagger Uses Magic |
| ダガーになぐられ | Hit by Dagger |
| ダハーカ | Dahaka |
| ダミー | Dummy |
| ダンタリアン | Dantalian |
| ツイスター | Twister |
| ツノ | Horn |
| ツノってかわいいでしょ? | Isn't my horn cute? |
| ツメ | Claw |
| ティアマット | Tiamat |
| テイル | Tail |
| テロップ用0 | For caption 0 |
| テロップ用1 | For caption 1 |
| テロップ用2 | For caption 2 |
| テロップ用3 | For caption 3 |
| テロップ用4 | For caption 4 |
| テロップ用5 | For caption 5 |
| デス | Death |
| デスカッター | Death Cutter |
| デスゲイズ | Deathgaze |
| デモンズクロー | Demon's Claw |
| デルタアタック | Delta Attack |
| デンドロビウム | Dendrobium |
| トランスフル | Transfer |
| トランス・クジャ | Trance Kuja |
| トリックスパロー | Trick Sparrow |
| トロール | Troll |
| トンベリ | Tonberry |
| ドッペルゲンガー | Doppelganger |
| ドラゴンゾンビ | Dragon Zombie |
| ドラゴンフライ | Dragonfly |
| ドレイン | Drain |
| ナイフ | Knife |
| ニュートンリング | Neutron Ring |
| ニンフ | Nymph |
| ニンフにもたのむ | See to Nymph, too |
| ノコギリ | Saw |
| ノール | Gnoll |
| ノールアタック | Gnoll Attack |
| ハネ | Feather |
| ハーゲン | Hagen |
| ハーデス | Hades |
| バイオ | Bio |
| バクー | Baku |
| バクー仮面右 | Baku's Mask, Right |
| バクー仮面左 | Baku's Mask, Left |
| バジリスク | Basilisk |
| バツ | False |
| バニシュ | Vanish |
| バンダースナッチ | Bandersnatch |
| バーサク | Berserk |
| パイソン | Python |
| パンプキンヘッド | Pumpkin Head |
| ヒギュ | HIGYU |
| ヒップホップ | Hip-Hop |
| ヒルギガース | Hilgigars |
| ファイア | Fire |
| ファイガ | Firaga |
| ファイダ | Fida |
| ファイラ | Fira |
| ファットプレス | Fat Press |
| ファング | Fang |
| フェイス | Faith |
| フェザーサークル | Feather Circle |
| フェニックスの尾くれー | Give me a Phoenix Down |
| フォトン | Photon |
| フレア | Flare |
| フレアスター | Flare Star |
| フレアパワーが解除された | Flare power was dispelled |
| フー、フッフッフッ | FUUU, fuffuffuh |
| ブライン | Blind |
| ブラインテイル | Blind Tail |
| ブラスター | Blaster |
| ブラックアニスくんにもよろしくね | Say hi to Black Annis, too |
| ブランク | Blank |
| ブリザガ | Blizzaga |
| ブリザド | Blizzard |
| ブリザラ | Blizzara |
| ブレイク | Break |
| ブレイザビートル | Blazer Beetle |
| ブレイズ | Blaze |
| ブーメラン | Boomerang |
| プチフレア | Petit Flare |
| プチメテオ | Petit Meteor |
| プラントスパイダ | Plant Spider |
| プラントブレイン | Plant Brain |
| プリゾンケージ | Prison Cage |
| プリン | Pudding |
| プロテス | Protect |
| プロペラウィンド | Propeller Wind |
| ヘイスト | Haste |
| ヘクトアイズ | Hecteyes |
| ヘッジホッグパイ | Hedgehog Pie |
| ヘッドアタック | Head Attack |
| ベアトリクス | Beatrix |
| ベネロ | Benero |
| ベヒーモス | Behemoth |
| ホエールゾンビ | Whale Zombie |
| ホワイトウィンド | White Wind |
| ホー、ホッホッホッ | HOOO, hohhohhoh |
| ホーリー | Holy |
| ボム | Bomb |
| ポイズン | Poison |
| ポイズンクロー | Poison Claw |
| ポーリー | Pholy |
| マイコニド | Myconid |
| マイティーガード | Mighty Guard |
| マインドブラスト | Mind Blast |
| マジックハンマー | Magic Hammer |
| マジックヴァイス | Magic Vice |
| マスタードボム | Mustard Bomb |
| マトラマジック | Matra Magic |
| マリリス | Marilith |
| マル | True |
| マンドラゴラ | Mandragora |
| ミニマム | Minimum |
| ミミック | Mimic |
| ミルストーム | Millstorm |
| ムシュフシュ | Mushussu |
| ムー | Mu |
| ムーバー | Mover |
| ムーンストーンくれない? | Can I have a Moonstone? |
| メイワクカウンター | Nuisance Counter |
| メイワクテイル | Nuisance Tail |
| メイワクナイフ | Nuisance Knife |
| メイワク消化液 | Nuisance Juices |
| メイワク粘液 | Nuisance Mucus |
| メテオ | Meteor |
| メテオカウンター | Meteor Counter |
| メテオパワーが解除された | Meteor power was dispelled |
| メルティジェミニ | Melty Gemini |
| モットモット | MORE MORE |
| モルボル | Morbol |
| ヤーン | Yarn |
| ライフいがぐり | Life Burr |
| ライブラ | Libra |
| ラグタイムマウス | Ragtime Mouse |
| ラニ | Lani |
| ラピッドファイア | Rapid Fire |
| ラミア | Lamia |
| ラルヴァイマーゴ | Larva Imago |
| ラルヴァラーヴァ | Larvalarva |
| ランドウォーム | Land Worm |
| リザードマン | Lizard Man |
| リッチ | Lich |
| リフレク | Reflect |
| リミットグローヴ | Limit Glove |
| リングコマンダー | Ring Commander |
| レア王 | King Leare |
| レイス | Wraith |
| レッドクリッパー | Red Clipper |
| レディーバグ | Ladybug |
| レディーバグにもよろしくの | Give my best to Ladybug, too |
| レビテト | Levitate |
| レベル4ホーリー | Level 4 Holy |
| レベル5デス | Level 5 Death |
| ローリンローリン | Rollin' Rollin' |
| ワイアード | Wyerd |
| ワイマール | Weimar |
| ワタシ、アル | I @Q |
| ワームヒュドラ | Worm Hydra |
| ヴァイス | Vice |
| ヴァリア・ピラ | Valia Pira |
| ヴェパル | Vepar |
| ・・・・・・ | ...... |
| 一刀両断 | Cleave in Two |
| 一直線 | In a Line |
| 世界に砂漠は1つしかない? | There is only one desert in the world? |
| 世話のやける奴だぜ、まったく | Good grief, you're a real handful |
| 両手死に | Both Arms Die |
| 串刺し | Skewer |
| 今日はこの辺で | That's all for today |
| 体当たり | Body Blow |
| 催眠術 | Hypnosis |
| 光る目 | Gleaming Eyes |
| 兜割り | Helm Splitter |
| 切りきざむ | Carve Up |
| 刺す | Sting |
| 前ぶつかり | Bump Front |
| 前進 | Advance |
| 前進2 | Advance 2 |
| 剣に力をたくわえ始めた | He has begun storing power in his sword |
| 剣の舞 | Sword Dance |
| 剣の雨 | Rain of Swords |
| 力吸収 | Absorb Strength |
| 包丁 | Knife |
| 原石くれんかの | Won't you give me some Ore? |
| 原石くれー | Give me Ore |
| 原石ちょうだいな | Ore, please |
| 原石ほしいな | I want some Ore |
| 反撃の角 | Horn of Retaliation |
| 右いどう | Move Right |
| 右のつた | Right Vine |
| 右の触手 | Right Tentacle |
| 右ふりむき | Turn Right |
| 右ぶつかり | Bump Right |
| 右触手死に | Right Tentacle Dies |
| 合計個ノ妖紅珠ヲ検出シマシタ | A TOTAL OF  BEWITCHING RED GEMS DETECTED |
| 吸収 | Absorb |
| 吸血 | Bloodsuck |
| 吹雪 | Blizzard Gale |
| 呼ぶ | Call |
| 喜ぶ | Rejoice |
| 喜ぶ2 | Rejoice 2 |
| 回転斬り | Spinning Slash |
| 土のガーディアン | Earth Guardian |
| 地震 | Earthquake |
| 変しん | Transform |
| 夜 | Night |
| 大地のパワー | Power of the Earth |
| 大砲 | Cannon |
| 女兵 | Woman Soldier |
| 少しはやるじゃないの | You're not half bad |
| 左いどう | Move Left |
| 左のつた | Left Vine |
| 左の触手 | Left Tentacle |
| 左ふりむき | Turn Left |
| 左ぶつかり | Bump Left |
| 左触手死に | Left Tentacle Dies |
| 帯電 | Charge |
| 強化された我らガーディアン | We are the strengthened Guardians |
| 徐々に石化 | Gradual Petrify |
| 念力 | Telekinesis |
| 思い知ったかしら? | Have you learned your lesson? |
| 急降下 | Nosedive |
| 悪魔のキッス | Devil's Kiss |
| 悪魔の瞳 | Eyes of the Devil |
| 戦うしゃべり0 | Battle Talk 0 |
| 戦うしゃべり1 | Battle Talk 1 |
| 戦うしゃべり2 | Battle Talk 2 |
| 戦うしゃべり3 | Battle Talk 3 |
| 戻る | Return |
| 押しつぶす | Crush |
| 指液 | Finger Fluid |
| 攻撃体勢 | Attack Stance |
| 攻撃力が上がった | Attack power went up |
| 斬り抜く | Slash Through |
| 斬り活く | Slash Through |
| 斬る | Slash |
| 暗闇 | Darkness |
| 最近どんな感じ? | How've you been lately? |
| 月光斬り | Moonlight Slash |
| 木の葉乱舞 | Leaf Dance |
| 死に | Dying |
| 死に0 | Death 0 |
| 死に1 | Death 1 |
| 死に2 | Death 2 |
| 死に3 | Death 3 |
| 死にいちへいどう | Death at Pos. 1 |
| 死にカメラ0 | Death Camera 0 |
| 死にカメラ1 | Death Camera 1 |
| 死にカメラ2 | Death Camera 2 |
| 死にカメラ3 | Death Camera 3 |
| 死にシーケンス | Death Sequence |
| 死のルーレット | Roulette of Death |
| 死の宣告 | Death Sentence |
| 死神のろうそく | Reaper's Candle |
| 殴り倒す | Knock Down |
| 毒消しちょうだいな | An Antidote, please |
| 毒針カウンター | Poison Needle Counter |
| 水鉄砲 | Water Gun |
| 永遠の闇 | Eternal Darkness |
| 沈黙のキック | Kick of Silence |
| 泡子 | Bubble Kid |
| 波動 | Wave |
| 溶岩鉄砲 | Lava Gun |
| 火がきえた | The fire went out |
| 火がついた | It caught fire |
| 火炎放射 | Flamethrower |
| 火炎斬り | Flame Slash |
| 灼熱 | Scorching Heat |
| 炎葉乱舞 | Fire Leaf Dance |
| 焔色の髪の男 | Flame-Haired Man |
| 爪 | Claw |
| 牙 | Fang |
| 猛毒パウダー | Venom Powder |
| 猛毒ブレス | Venom Breath |
| 発 | Fire |
| 登場 | Appear |
| 白魔法使いたいです | I want to use white magic |
| 盗む | Steal |
| 真空波 | Vacuum Wave |
| 瞬間移動 | Teleport |
| 石つぶて | Stone Shower |
| 石化 | Petrify |
| 砂嵐 | Sandstorm |
| 神竜 | Shinryu |
| 私はいつでも復活する | I will always revive |
| 突進 | Rush |
| 笑う | Laugh |
| 粘液 | Mucus |
| 糸 | Thread |
| 紙嵐 | Paper Storm |
| 羽音 | Buzz |
| 脳みそを吸いとった | It sucked out your brains |
| 腰を抜かす | Legs Give Out |
| 舌 | Tongue |
| 花粉 | Pollen |
| 苦戦しているようじゃな | You seem to be having a hard fight |
| 衝撃波 | Shock Wave |
| 裁きの刃 | Blade of Judgment |
| 触角 | Feeler |
| 誘惑 | Seduce |
| 諸手斬り | Two-Handed Slash |
| 謎の仮面男 | Mysterious Masked Man |
| 赤は物理 | Red is physical |
| 赤竜 | Red Dragon |
| 起こす | Wake Up |
| 超音波 | Ultrasonic Wave |
| 足 | Leg |
| 軽くなる | Get Light |
| 逃げる | Run Away |
| 逃げるCALC | Run Away CALC |
| 逃げるEVT | Run Away EVT |
| 逃花 | Escape |
| 逃走 | Escape |
| 遅いぜ | Too slow |
| 重くなる | Get Heavy |
| 金の針ちょうだーい | Gimme a Gold Needle |
| 金切り声 | Shriek |
| 針 | Needle |
| 鉄巨人 | Iron Giant |
| 銀竜 | Silver Dragon |
| 防御システム、停止シマス | DEFENSE SYSTEM SHUTTING DOWN |
| 防御システムノ、性能ヲ向上シマス | RAISING PERFORMANCE OF DEFENSE SYSTEM |
| 防御中 | Guarding |
| 隠れる | Hide |
| 雷鳴剣 | Thunderclap Sword |
| 霧 | Mist |
| 霧の魔獣 | Mist Demon |
| 青の衝撃 | Blue Shock |
| 青は魔法 | Blue is magic |
| 風 | Wind |
| 食べる | Eat |
| 飲み込む | Swallow |
| 髪を直す | Fix Hair |
| 魔力吸収 | Absorb Magic |
| 黒のワルツ1号 | Black Waltz No. 1 |
| 黒のワルツ2号 | Black Waltz No. 2 |
| 黒のワルツ3号 | Black Waltz No. 3 |
| 黒魔道士タイプA | Black Mage Type A |
| 黒魔道士タイプB | Black Mage Type B |
| 黒魔道士タイプC | Black Mage Type C |
