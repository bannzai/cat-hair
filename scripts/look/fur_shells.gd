class_name FurShells
extends RefCounted
## 猫の体の表面の短い毛並み。床に落ちる毛 (HairField) とは別で、取れる毛の本数に数えない。
## 体と同じメッシュを少しずつ外へふくらませて重ね、外の層ほど毛の先だけを残して描く。

## 重ねる層の数。寄りの撮影 (0.75 m) で層の段が見えない数
const LAYERS: int = 14
## 毛の長さ (m)。頂点の色の不透明度 (0〜1) を掛けた長さになる
const LENGTH_M: float = 0.013
## 毛の束の画像が 1 回繰り返す長さ (m)。画像の中の束の太さが 4 mm ほどになり、離れても毛並みと分かる
const TUFT_REPEAT_M: float = 0.07
## 毛の束のノイズの細かさ (画素あたりの周期)
const TUFT_FREQUENCY: float = 0.06

## 頂点の色の不透明度 = その場所の毛の長さの割合。毛は後ろと下へ寝かせる
const SHADER_CODE: String = """
shader_type spatial;
uniform sampler2D tufts : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layers;
uniform float fur_length;
uniform float repeat_m;
varying vec3 root;
varying vec3 facing;
varying float height;

void vertex() {
	height = (float(INSTANCE_ID) + 1.0) / layers;
	root = VERTEX;
	facing = NORMAL;
	vec3 comb = vec3(0.0, -0.55, 0.85);
	comb -= NORMAL * dot(comb, NORMAL);
	VERTEX += (NORMAL * height + comb * height * height * 0.8) * fur_length * COLOR.a;
}

void fragment() {
	vec3 weight = pow(abs(normalize(facing)), vec3(6.0));
	weight /= weight.x + weight.y + weight.z;
	vec3 p = root / repeat_m;
	float tuft = texture(tufts, vec2(p.z * 0.4, p.y)).r * weight.x
		+ texture(tufts, vec2(p.x, p.z * 0.4)).r * weight.y
		+ texture(tufts, vec2(p.x, p.y * 0.4)).r * weight.z;
	if (tuft < mix(0.1, 0.92, height)) {
		discard;
	}
	vec3 linear_color = mix(
		pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92,
		lessThan(COLOR.rgb, vec3(0.04045))
	);
	ALBEDO = linear_color * mix(0.5, 1.12, height);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
"""

## 全部の猫で使い回す毛並みの材質
static var _material: ShaderMaterial = null


## 体のメッシュ mesh の表面に重ねる毛並みのノード (名前は Fur)
static func build(mesh: ArrayMesh) -> MultiMeshInstance3D:
	var shells: MultiMesh = MultiMesh.new()
	shells.transform_format = MultiMesh.TRANSFORM_3D
	shells.mesh = mesh
	shells.instance_count = LAYERS
	for layer: int in range(LAYERS):
		shells.set_instance_transform(layer, Transform3D.IDENTITY)
	var fur: MultiMeshInstance3D = MultiMeshInstance3D.new()
	fur.name = "Fur"
	fur.multimesh = shells
	fur.material_override = _fur_material()
	fur.extra_cull_margin = LENGTH_M
	# 影は体のメッシュが落とすため、薄い層の影は重ねない
	fur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fur


## 毛並みの材質。最初に使う時に 1 回だけ作り、毛の束の画像もここで焼く
static func _fur_material() -> ShaderMaterial:
	if _material == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.seed = 41
		noise.frequency = TUFT_FREQUENCY
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		# 束の中心 (距離 0) を毛の先にするため、明るさを反転する
		var image: Image = noise.get_seamless_image(
			ModelMaterials.IMAGE_SIZE, ModelMaterials.IMAGE_SIZE, true
		)
		image.convert(ModelMaterials.IMAGE_FORMAT)
		var shader: Shader = Shader.new()
		shader.code = SHADER_CODE
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material.set_shader_parameter("tufts", ModelMaterials.to_texture(image))
		_material.set_shader_parameter("layers", float(LAYERS))
		_material.set_shader_parameter("fur_length", LENGTH_M)
		_material.set_shader_parameter("repeat_m", TUFT_REPEAT_M)
	return _material
