class_name WindowViews
extends RefCounted
## 屋敷とホテルの窓の外に見える、模型調の丸い景色の絵 (空・雲・丘・木・家) を描く共通のコード。決まりは documents/ART_STYLE.md。

## 絵の 1 辺の画素数。1.5 m の窓に寄って見ても木の輪郭の段が見えない最小の解像度
const VIEW_SIZE: int = 256
## 景色ごとの色。どの部屋の窓に使うかは部屋の配色 ("view") が決める。sky は空の上、horizon は地平の空、far は奥の丘、near は手前の丘、crown は木の葉、
## accent は手前の花と家の屋根
const SCENES: Array[Dictionary] = [
	# 玄関: 前庭。緑の丸い木と赤い花
	{
		"sky": Color("7cc4e8"),
		"horizon": Color("e4f3ee"),
		"far": Color("8fbf7a"),
		"near": Color("5f9f4c"),
		"crown": Color("3f7f3c"),
		"accent": Color("e0563c"),
		"houses": false
	},
	# 居間: 秋の果樹園
	{
		"sky": Color("8cc9e6"),
		"horizon": Color("fbe9c8"),
		"far": Color("d9b45c"),
		"near": Color("b98a3a"),
		"crown": Color("c9602a"),
		"accent": Color("f0c040"),
		"houses": false
	},
	# 書斎: 夕方の丘の村
	{
		"sky": Color("d98f9a"),
		"horizon": Color("fbd9a8"),
		"far": Color("8d7fa8"),
		"near": Color("5d6f8c"),
		"crown": Color("3f5a6c"),
		"accent": Color("c4503c"),
		"houses": true
	},
	# 食堂: 花畑と海辺の村
	{
		"sky": Color("6fbbe6"),
		"horizon": Color("d8f0f4"),
		"far": Color("4f9fb4"),
		"near": Color("86b85a"),
		"crown": Color("4c8c50"),
		"accent": Color("e88aa8"),
		"houses": true
	},
	# ホテルの表側: 朝焼けの町並み
	{
		"sky": Color("e59aa6"),
		"horizon": Color("fde3c4"),
		"far": Color("b79ac4"),
		"near": Color("7f9f8a"),
		"crown": Color("4f7f72"),
		"accent": Color("d0587c"),
		"houses": true
	},
	# ホテルの裏側: 湾と島
	{
		"sky": Color("5fa8dc"),
		"horizon": Color("fdeccb"),
		"far": Color("3f8fae"),
		"near": Color("8fae6a"),
		"crown": Color("3f8f78"),
		"accent": Color("e8784c"),
		"houses": false
	},
]


## index 番目の部屋の窓の外の景色の絵 (景色の数を超えたら最初の景色から繰り返す)
static func make_view(index: int) -> Image:
	var scene: Dictionary = SCENES[index % SCENES.size()]
	var image: Image = Image.create(VIEW_SIZE, VIEW_SIZE, false, Image.FORMAT_RGBA8)
	for y: int in range(VIEW_SIZE):
		var height: float = float(y) / float(VIEW_SIZE)
		var color: Color = (scene["sky"] as Color).lerp(scene["horizon"], minf(height / 0.6, 1.0))
		image.fill_rect(Rect2i(0, y, VIEW_SIZE, 1), color)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 200 + index % SCENES.size()
	# 雲は丸を 4 つ並べた塊
	for cloud: int in range(3):
		var at: Vector2 = Vector2(0.15 + 0.33 * float(cloud), rng.randf_range(0.10, 0.30))
		for puff: int in range(4):
			_disc(
				image,
				at + Vector2(0.045 * float(puff) - 0.07, -0.012 * float(puff % 2)),
				Vector2(0.05, 0.032),
				Color(1.0, 0.98, 0.94)
			)
	for hill: int in range(3):
		_disc(
			image,
			Vector2(0.1 + 0.42 * float(hill), 0.86),
			Vector2(0.38, rng.randf_range(0.28, 0.36)),
			scene["far"]
		)
	if scene["houses"]:
		for house: int in range(4):
			_house(
				image,
				Vector2(0.16 + 0.22 * float(house), rng.randf_range(0.66, 0.72)),
				scene["accent"]
			)
	_disc(image, Vector2(0.3, 1.12), Vector2(0.8, 0.40), scene["near"])
	_disc(image, Vector2(0.9, 1.14), Vector2(0.6, 0.38), (scene["near"] as Color).lightened(0.08))
	for tree: int in range(6):
		var foot: Vector2 = Vector2(0.06 + 0.18 * float(tree), rng.randf_range(0.74, 0.86))
		var size: float = rng.randf_range(0.055, 0.085)
		_disc(image, foot + Vector2(0.0, -size * 0.3), Vector2(0.010, size), Color("6b4028"))
		for lobe: Vector2 in [Vector2(-0.6, -1.4), Vector2(0.6, -1.4), Vector2(0.0, -2.1)]:
			_disc(
				image,
				foot + lobe * size,
				Vector2(size, size),
				(scene["crown"] as Color).lightened(rng.randf_range(0.0, 0.12))
			)
	for flower: int in range(26):
		_disc(
			image,
			Vector2(rng.randf(), rng.randf_range(0.88, 0.99)),
			Vector2(0.012, 0.011),
			scene["accent"]
		)
	return image


## 絵の幅と高さに対する比率の位置 center に、上が明るく下が暗い楕円を描く。縁は 1 画素ぼかす
static func _disc(image: Image, center: Vector2, radii: Vector2, color: Color) -> void:
	var middle: Vector2 = center * float(VIEW_SIZE)
	var reach: Vector2 = radii * float(VIEW_SIZE)
	for y: int in range(
		maxi(0, floori(middle.y - reach.y)), mini(VIEW_SIZE, ceili(middle.y + reach.y) + 1)
	):
		for x: int in range(
			maxi(0, floori(middle.x - reach.x)), mini(VIEW_SIZE, ceili(middle.x + reach.x) + 1)
		):
			var offset: Vector2 = (Vector2(x, y) - middle) / reach
			var cover: float = clampf((1.0 - offset.length()) * minf(reach.x, reach.y), 0.0, 1.0)
			if cover <= 0.0:
				continue
			var lit: Color = color.lightened(maxf(0.0, -offset.y) * 0.16).darkened(
				maxf(0.0, offset.y) * 0.22
			)
			image.set_pixel(x, y, image.get_pixel(x, y).lerp(lit, cover))


## 白い壁と丸みのある屋根の小さな家を、足元の中心 foot に描く
static func _house(image: Image, foot: Vector2, roof: Color) -> void:
	var unit: float = float(VIEW_SIZE)
	_disc(image, foot + Vector2(0.0, -0.075), Vector2(0.062, 0.045), roof)
	(
		image
		. fill_rect(
			Rect2i(
				Vector2i((foot + Vector2(-0.045, -0.07)) * unit),
				Vector2i(Vector2(0.09, 0.09) * unit)
			),
			Color("f4e6cc"),
		)
	)
	(
		image
		. fill_rect(
			Rect2i(
				Vector2i((foot + Vector2(-0.012, -0.045)) * unit),
				Vector2i(Vector2(0.024, 0.03) * unit)
			),
			Color("f7c65a"),
		)
	)
