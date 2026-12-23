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

## 決まりを作る共通のコード

| 決まり | 場所 |
| --- | --- |
| 形 (角の丸い箱・回転体・球・筒を足して 1 つのメッシュにする) | `ModelBuilder` (`scripts/look/model_builder.gd`) |
| 色と材質 (木・布・塗装・真鍮・灯り) | `ModelMaterials` (`scripts/look/model_materials.gd`) |
| 屋敷の家具 | `scripts/mansion/furniture_models.gd` |
| 屋敷の部屋ごとの配色・主役の物・壁の飾り・天井の灯り・窓枠とカーテン | `MansionDecor` (`scripts/look/mansion_decor.gd`) |
| 猫の形と顔 | `CatShape` (`scripts/automation/cat_shape.gd`) |
| 猫の体の表面の毛並み (床の毛とは別) | `FurShells` (`scripts/look/fur_shells.gd`) |
| 大型の道具・アンドロイド・加工機・ダンプカー・粘着シート | `scripts/tools/big_tool_models.gd` |
| 乗り物 4 種の運転席 | `scripts/tools/cockpit_models.gd` |
| 買取業者 | `TraderShape` (`scripts/look/trader_shape.gd`) |
| ホテルの客室の配色・主役の物・天井の灯り | `HotelDecor` (`scripts/building/hotel_decor.gd`) |
| ホテル・猫島・街に置く物 | `scripts/building/local_objects.gd` |
| 猫島と街の床・柵・門・空・遠景と、ホテルの部屋番号の札 | `scripts/building/scenery.gd` |
| 猫にちなんだ形 (肉球・魚・猫の耳) | `BuildingMotifs` (`scripts/building/building_motifs.gd`) |
| 窓の外の景色 | `WindowViews` (`scripts/look/window_views.gd`) |
| 部屋の光・影・色の環境と、床・天井・敷物の材質 | `LookPrototypeRoom` (`scripts/look/look_prototype_room.gd`) |

色・寸法・光の強さの値は、上のコードを正とする。
