# 絵柄の決まり

『Oh My Fur!』の見た目を作る・変える時に先に読む文書。形と色は、丸く可愛い模型調に全部そろえる。本物らしさは、光・布や木の材質・毛の量で出す (owner の決定。[DIRECTION.md](DIRECTION.md)「決めたこと」の 2026-12-23 の行)。

「模型調」は、丸い形・暖かい光・はっきりした色で作った、手作りの模型のような絵柄を指す。物の置き方と、owner が指摘した不自然さは [STAGE_MAKING_NOTES.md](STAGE_MAKING_NOTES.md) を読む。

## 形

- 角はすべて丸める。箱のままの板・面を見える所に残さない。丸みの半径は、大きな家具で 2〜4 cm、棚板や枠で 2 cm 前後、本のような小物で 1 cm を目安にする
- 比率は実物より太く短くする。脚・枠・取っ手は、離れて見ても形が読める太さにする。細い線の模様や彫刻は付けない
- 輪郭だけで何の物か分かる形にする。布の物 (座面・クッション) は中央をふくらませる
- 物は壁・床・天井・ほかの物に付ける。宙に浮かせない
- 部屋には、ひと目でどの部屋か分かる主役の物を 1 つ置き、まわりに猫にちなんだ小物を足す
- 毛の付く面は、表面を平らに近くし、毛の面の位置 (`scripts/mansion/mansion_builder.gd` の比率の定数と `scripts/mansion/object_face_rules.gd`) にそろえる。ずれると毛が宙に浮くか物に埋まる

## 色

- 色は `ModelMaterials.PALETTE` (`scripts/look/model_materials.gd`) から選ぶ。足りない時は、そこに名前を付けて足す。窓の外の景色の絵の色だけは、絵ごとに `WindowViews` に置く
- 1 つの部屋は、壁の色 1 つ・木の色 2 つ・布の差し色 2〜3 つにまとめ、隣の部屋と壁の色を変える
- 毛の付く布は、中くらいの明るさの、はっきりした色にする。白・黒・三毛のどの毛も埋もれないようにするため
- 灰色のままの面と、真っ黒・真っ白の面を作らない

## 材質

- 本物らしさは、色の写真ではなく表面の細かさで出す。布は織り目の凹凸の写真 (`assets/textures/`)、木は生成した木目、塗装はごく薄い色むらを使う
- 布と木はつやを抑える (粗さは布 0.95・木 0.5 前後)。体や家具をつるりとした無地にしない
- 金具は真鍮 1 種にそろえる。鏡のように部屋を映す金属を使わない
- 写真のように細かい既製の 3D モデルを、模型調の物と同じ画面に混ぜない

## 光

- 主な光は、窓から差す昼の光と、暖かい色の灯りの 2 つ。昼の光は少し青い白にして床に窓の形の明るい所を作り、灯りは部屋の隅まで見せて全体を暖かい色に見せる
- 影は真っ黒にしない。環境の光で、影の中の形と色が読める明るさに保つ
- 光る物 (電球・窓の外の景色) は、白く飛ばさず色が見える強さにする
- 部屋の飾りの灯りと窓枠は影を落とさない (部屋を照らす光をさえぎるため)

## 画面の表示

題名の画面・遊んでいる間の表示・メニューも、部屋と同じ模型調にそろえる (owner の決定。[DIRECTION.md](DIRECTION.md)「決めたこと」の 2026-12-24 の行)。

- 面: 生成りの明るい面に、蜂蜜色の木の縁を付け、下に影になった木の色の厚みを見せる。遊んでいる間の面は 3D の絵をわずかに透かすだけにし、どの建物を背景にしても文字が読める濃さにする
- 文字: 焦げ茶。補足は 1 段薄い茶にする。面を持たずに 3D の絵の上へ出す文字は、生成りの字に焦げ茶の縁取りを付ける
- 角: すべて丸める。メニューの面を大きく、その中の札・押せる物を小さくする
- 強い色: 青緑の布の色の 1 色だけにし、品物とお金が動く押せる物 (売る・買う・レベルを上げる・次の建物へ進む) と、選んでいる物の印に使う。ほかの押せる物は薄い木の色にする
- 知らせの色: 失敗の知らせの文字と、消耗品の残りが少ない時の面にだけ、れんが色を使う。面に使う時は上の文字を生成りにする
- 押せる物: 下の厚みで浮いて見せ、押している間は厚みを無くす。押せない物は厚みを付けず、色を薄くする
- 道具の絵は線の絵のまま、文字か強い色で出す
- 題名の画面: 生成りの太い字に焦げ茶の縁と厚みを付けて 1 字ずつ傾け、その上に三毛猫を寝そべらせる。絵はこのプロジェクトで描く
- 情報の量と位置は控えめのままにし、部屋の絵を隠さない

## 決まりを作る共通のコード

| 決まり | 場所 |
| --- | --- |
| 形 (角の丸い箱・回転体・球・筒を足して 1 つのメッシュにする) | `ModelBuilder` (`scripts/look/model_builder.gd`) |
| 色と材質 (木・布・塗装・真鍮・灯り) | `ModelMaterials` (`scripts/look/model_materials.gd`) |
| 屋敷の家具 | 形は `designs/furniture/` の設計から作った glb、部品ごとの材質は `scripts/mansion/furniture_models.gd` ([ADR 0004](adr/0004-furniture-shapes-from-3d-builds-as-glb.md)) |
| 屋敷のスーツ掛け | 形は `designs/clothes/` の設計から作った glb、置き方は `scripts/mansion/object_shapes.gd` ([ADR 0005](adr/0005-other-object-shapes-from-3d-builds.md)) |
| 屋敷の部屋ごとの配色・主役の物・壁の飾り・天井の灯り・窓枠とカーテン | `MansionDecor` (`scripts/look/mansion_decor.gd`)。形は `designs/decor/` の設計から作った glb |
| 猫の形と顔 | `CatShape` (`scripts/automation/cat_shape.gd`)。体と脚の形は `designs/cat/` の設計から作った glb、毛色と毛の長さと顔の部品はコード ([ADR 0006](adr/0006-cat-and-robot-shapes-from-3d-builds.md)) |
| 掃除ロボット | `LookPrototypeRoom.add_robot_body` (`scripts/look/look_prototype_room.gd`)。形は `designs/robot/` の設計から作った glb |
| 猫の体の表面の毛並み (床の毛とは別) | `FurShells` (`scripts/look/fur_shells.gd`) |
| 手に持つ道具と手 | 形は `designs/tools/` の設計から作った glb、材質と持ち方は `scripts/tools/hand_tool_models.gd` |
| 探し物 | `FoundItemShapes` (`scripts/requests/found_item_shapes.gd`)。形は `designs/tools/` の設計から作った glb |
| 大型の道具・アンドロイド・加工機・ダンプカー・粘着シート | `scripts/tools/big_tool_models.gd`。粘着シートのほかの形は `designs/machines/` の設計から作った glb |
| 乗り物 4 種の運転席 | `scripts/tools/cockpit_models.gd`。形は `designs/machines/` の設計から作った glb |
| 買取業者 | `TraderShape` (`scripts/look/trader_shape.gd`)。形は `designs/trader/` の設計から作った glb |
| ホテルの客室の配色・主役の物・天井の灯り | `HotelDecor` (`scripts/building/hotel_decor.gd`)。形は `designs/buildings/` の設計から作った glb |
| ホテル・猫島・街に置く物 | 形は `designs/buildings/` の設計から作った glb、置き方は `scripts/building/local_objects.gd` |
| 猫島と街の床・柵・門・空・遠景と、ホテルの部屋番号の札 | `scripts/building/scenery.gd`。街灯・ヨット・街路樹・灯台・店の形は `designs/buildings/` の設計から作った glb |
| 猫にちなんだ形 (肉球・魚・猫の耳) | `BuildingMotifs` (`scripts/building/building_motifs.gd`)。形は `designs/buildings/` の設計から作った glb |
| 窓の外の景色 | `WindowViews` (`scripts/look/window_views.gd`) |
| 部屋の光・影・色の環境と、床・天井・敷物の材質 | `LookPrototypeRoom` (`scripts/look/look_prototype_room.gd`) |
| 画面の表示の色・角・面・文字の大きさ・押せる物 | `UiTheme` (`scripts/ui/ui_theme.gd`) |
| 題名の題字と猫の絵 | `TitleLogo` (`scripts/ui/title_logo.gd`) |

色・寸法・光の強さの値は、上のコードを正とする。
