class_name ModelMaterials
extends RefCounted
## 模型調の材質 (色のそろった木・布・塗装・真鍮・灯り) を作る共通のコード。決まりは documents/ART_STYLE.md。
## 本物らしさは色ではなく表面の細かさ (木目・布の織り目) で出すため、色は PALETTE から選び、写真は凹凸だけを使う。

## 布の織り目の凹凸の写真 (Poly Haven の CC0。出典は assets/CREDITS.md)
const WEAVE_CARPET: Texture2D = preload(
	"res://assets/textures/dirty_carpet/dirty_carpet_nor_gl_1k.jpg"
)
## 編み物の凹凸の写真
const WEAVE_KNIT: Texture2D = preload(
	"res://assets/textures/knitted_fleece/knitted_fleece_nor_gl_1k.jpg"
)
## 杉綾の生地の凹凸の写真
const WEAVE_WOOL: Texture2D = preload(
	"res://assets/textures/poly_wool_herringbone/poly_wool_herringbone_nor_gl_1k.jpg"
)
## 写真 1 枚が写す実物の幅 (m)。この長さで繰り返すと織り目が実物の大きさになる。大きさは Poly Haven の API
## (https://api.polyhaven.com/assets?t=textures) の dimensions (2026-11-27 に取得。600 mm・266 mm・270 mm)
const WEAVE_REPEAT_M: Dictionary = {WEAVE_CARPET: 0.6, WEAVE_KNIT: 0.27, WEAVE_WOOL: 0.27}

## 模型調の色。色の名前 -> 色。部屋の物はここから選ぶ (毛の白・黒・三毛が埋もれないよう、毛の付く布は中くらいの明るさにする)
const PALETTE: Dictionary = {
	&"cream": Color(0.93, 0.86, 0.72),
	&"honey_wood": Color(0.72, 0.42, 0.21),
	&"walnut": Color(0.40, 0.20, 0.11),
	&"teal": Color(0.08, 0.38, 0.36),
	&"coral": Color(0.70, 0.24, 0.14),
	&"mustard": Color(0.86, 0.57, 0.14),
	&"berry": Color(0.46, 0.09, 0.12),
	&"navy": Color(0.10, 0.13, 0.23),
	&"leaf": Color(0.23, 0.43, 0.17),
	&"brass": Color(0.83, 0.58, 0.22),
	&"ink": Color(0.07, 0.06, 0.07),
	&"rubber": Color(0.24, 0.20, 0.21),
	&"rose": Color(0.85, 0.42, 0.40),
	&"sage_wall": Color(0.40, 0.55, 0.42),
	&"honey_wall": Color(0.86, 0.62, 0.34),
	&"blue_wall": Color(0.24, 0.36, 0.50),
	&"terracotta_wall": Color(0.76, 0.38, 0.31),
	&"lilac_wall": Color(0.52, 0.42, 0.62),
	&"blush_wall": Color(0.82, 0.55, 0.53),
	&"mint_wall": Color(0.36, 0.60, 0.56),
	&"plum_wall": Color(0.36, 0.20, 0.34),
	&"sky_blue": Color(0.16, 0.42, 0.62),
	&"slate": Color(0.29, 0.34, 0.45),
	&"sea": Color(0.05, 0.36, 0.48),
	&"shallows": Color(0.16, 0.58, 0.60),
	&"ginger_fur": Color(0.86, 0.50, 0.20),
	&"gray_fur": Color(0.36, 0.36, 0.40),
	&"white_fur": Color(0.92, 0.86, 0.76),
	&"black_fur": Color(0.20, 0.17, 0.18),
	&"skin": Color(0.88, 0.62, 0.46),
	&"lamp_glow": Color(1.0, 0.80, 0.50),
}

## 生成する画像の 1 辺の画素数。木目 (0.8 m で繰り返す) が 1280x720 の撮影で潰れない最小の解像度
const IMAGE_SIZE: int = 256
## 画素の形式。RGB8 は Vulkan (CI の lavapipe) が受け付けず WARNING を出すため (PR #30 の CI で観測) RGBA8 にする
const IMAGE_FORMAT: Image.Format = Image.FORMAT_RGBA8
## 木目の画像が 1 回繰り返す長さ (m)
const WOOD_REPEAT_M: float = 0.8
## 布と塗装の色むらの画像が 1 回繰り返す長さ (m)
const MOTTLE_REPEAT_M: float = 0.5

## 作った材質 (種類と色から決まるキー -> 材質)。同じ材質を何度も作らず使い回す
static var _cache: Dictionary = {}
## 作った画像のテクスチャ (名前 -> テクスチャ)
static var _textures: Dictionary = {}


## 木の材質。grain_vertical は木目を縦 (Y) に流すか (脚・柱は縦、天板・棚板は横)
static func wood(color_name: StringName, grain_vertical: bool = false) -> StandardMaterial3D:
	var key: String = "wood/%s/%s" % [color_name, grain_vertical]
	if not _cache.has(key):
		_ensure_wood_textures()
		var suffix: String = "v" if grain_vertical else "h"
		var material: StandardMaterial3D = _textured(PALETTE[color_name], 0.5, WOOD_REPEAT_M)
		material.albedo_texture = _textures["wood_" + suffix]
		material.normal_enabled = true
		material.normal_texture = _textures["wood_normal_" + suffix]
		_cache[key] = material
	return _cache[key]


## 布の材質。weave は織り目の凹凸の写真 (WEAVE_*)
static func fabric(color_name: StringName, weave: Texture2D) -> StandardMaterial3D:
	var key: String = "fabric/%s/%s" % [color_name, weave.resource_path]
	if not _cache.has(key):
		var material: StandardMaterial3D = _textured(
			PALETTE[color_name], 0.95, WEAVE_REPEAT_M[weave]
		)
		material.albedo_texture = _mottle_texture()
		material.normal_enabled = true
		material.normal_texture = weave
		# 起毛した布の縁が光を拾って明るく見える分。0.15 は縁が白く浮かず、丸みの輪郭が見える強さ
		material.rim_enabled = true
		material.rim = 0.15
		material.rim_tint = 0.7
		_cache[key] = material
	return _cache[key]


## つや消しの塗装の材質 (壁・小物)
static func paint(color: Color, roughness_value: float = 0.8) -> StandardMaterial3D:
	var key: String = "paint/%s/%s" % [color.to_html(), roughness_value]
	if not _cache.has(key):
		var material: StandardMaterial3D = _textured(color, roughness_value, MOTTLE_REPEAT_M)
		material.albedo_texture = _mottle_texture()
		_cache[key] = material
	return _cache[key]


## 真鍮の材質。鏡のように部屋を映さず、玩具の金具のように色が見える金属感にする
static func brass() -> StandardMaterial3D:
	if not _cache.has("brass"):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = PALETTE[&"brass"]
		material.metallic = 0.45
		material.roughness = 0.38
		_cache["brass"] = material
	return _cache["brass"]


## 自分で光る材質 (電球・ろうそくの火・灯りの笠)
static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var key: String = "glow/%s/%s" % [color.to_html(), energy]
	if not _cache.has(key):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.6
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = energy
		_cache[key] = material
	return _cache[key]


## 物の局所座標の 3 方向から投影するテクスチャ付きの材質の土台 (物を回しても木目が物に付いて回る)
static func _textured(color: Color, roughness_value: float, repeat_m: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness_value
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE / repeat_m
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


## 横と縦の木目の色と凹凸を 1 回だけ作る
static func _ensure_wood_textures() -> void:
	if _textures.has("wood_h"):
		return
	var waves: Image = noise_image(0.012, 21)
	var fibers: Image = noise_image(0.09, 22)
	var horizontal: Image = Image.create(IMAGE_SIZE, IMAGE_SIZE, false, IMAGE_FORMAT)
	var vertical: Image = Image.create(IMAGE_SIZE, IMAGE_SIZE, false, IMAGE_FORMAT)
	for y: int in range(IMAGE_SIZE):
		for x: int in range(IMAGE_SIZE):
			# 年輪の縞 9 本 (整数なので端でつながる) をゆっくりしたノイズで曲げ、細い繊維のむらを足す
			var ring: float = (
				0.5
				+ (
					0.5
					* sin(
						TAU * (float(y) / float(IMAGE_SIZE) * 9.0 + waves.get_pixel(x, y).r * 0.7)
					)
				)
			)
			var shade: float = 0.76 + 0.16 * ring + 0.08 * fibers.get_pixel(x, y).r
			var color: Color = Color(shade, shade, shade)
			horizontal.set_pixel(x, y, color)
			vertical.set_pixel(y, x, color)
	for entry: Array in [["h", horizontal], ["v", vertical]]:
		var albedo: Image = entry[1]
		var normal: Image = albedo.duplicate() as Image
		normal.bump_map_to_normal_map(1.6)
		_textures["wood_" + String(entry[0])] = to_texture(albedo)
		_textures["wood_normal_" + String(entry[0])] = to_texture(normal)


## 手で塗ったような、ごく薄い色むらのテクスチャ
static func _mottle_texture() -> ImageTexture:
	if not _textures.has("mottle"):
		var noise: Image = noise_image(0.03, 31)
		var image: Image = Image.create(IMAGE_SIZE, IMAGE_SIZE, false, IMAGE_FORMAT)
		for y: int in range(IMAGE_SIZE):
			for x: int in range(IMAGE_SIZE):
				var shade: float = 0.9 + 0.1 * noise.get_pixel(x, y).r
				image.set_pixel(x, y, Color(shade, shade, shade))
		_textures["mottle"] = to_texture(image)
	return _textures["mottle"]


## 端でつながるノイズの明るさの画像
static func noise_image(frequency: float, noise_seed: int) -> Image:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	var image: Image = noise.get_seamless_image(IMAGE_SIZE, IMAGE_SIZE)
	image.convert(IMAGE_FORMAT)
	return image


## 画像を、遠くで縮めてもちらつかないテクスチャにする
static func to_texture(image: Image) -> ImageTexture:
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
