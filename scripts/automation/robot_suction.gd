class_name RobotSuction
extends MultiMeshInstance3D
## 掃除ロボット 1 台が毛を取った時に、取った毛の一部が周りから足元へ吸い寄せられて消える動き。
## 毛の向きと色は実際に取った毛のもので、本数の正は GameState (ここは見た目だけで、本数を持たない)。
## 時間は自分で進めず、AutomationController が advance を呼ぶ

## 毛の形と材質 (床の毛と同じもの)
const HairLook := preload("res://scripts/hair_look.gd")
## 1 回に見せる毛の本数の上限。1 回に取る 200 本を全部動かさなくても、周りから集まって見える数
const MAX_HAIRS: int = 36
## 1 本が吸い寄せられるのにかかる秒数。毛を取る間隔 (1 秒) の間に、遅れて出る毛も吸い終わる長さ
const FLIGHT_SECONDS: float = 0.5
## 最後の毛が最初の毛より遅れて動き出す秒数。1 回でまとまって消えず、続けて吸い込んで見えるようにする
const STAGGER_SECONDS: float = 0.3
## 動き出す所の、掃除ロボットの中心からの距離の範囲 (本体の半径に対する倍率)。取る毛は本体の下のものが多く、
## そのままでは本体に隠れて見えないため、本体の外まで離した所から動かす
const START_RADIUS_RATIO: Vector2 = Vector2(1.8, 3.2)
## 吸い寄せられる途中で浮く高さ (m)。0.05 m では床の毛に紛れて見えなかった (CI の撮影で確かめた) ため、
## 本体の高さの 2 倍ほどまで浮かせる
const ARC_M: float = 0.18
## 動き出す時の毛の大きさの倍率。床の毛と同じ大きさでは見分けられなかったため、毛の束に見える大きさにする
const START_SCALE: float = 3.0
## 吸い終わる時の毛の大きさの倍率。本体に入る時に、はみ出さない大きさ
const END_SCALE: float = 0.8

## 全部の台で使い回す毛の形
static var _hair_mesh: ArrayMesh = null
## 全部の台で使い回す毛の材質
static var _hair_material: Material = null

## 動かす毛の動き出しの姿 (掃除ロボットの中心から見た位置)
var _starts: Array[Transform3D] = []
## 吸い始めてからの秒数
var _elapsed: float = 0.0


## 毛を MAX_HAIRS 本まで動かせる、何も見せていない状態で作る
static func create() -> RobotSuction:
	if _hair_mesh == null:
		_hair_mesh = HairLook.build_mesh()
		_hair_material = HairLook.build_mansion_material()
	var suction: RobotSuction = RobotSuction.new()
	suction.name = "Suction"
	suction.multimesh = MultiMesh.new()
	suction.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	suction.multimesh.use_colors = true
	suction.multimesh.mesh = _hair_mesh
	suction.multimesh.instance_count = MAX_HAIRS
	suction.multimesh.visible_instance_count = 0
	suction.material_override = _hair_material
	suction.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return suction


## 前の回の毛を片付け、新しい回を始める
func restart() -> void:
	_starts.clear()
	_elapsed = 0.0
	multimesh.visible_instance_count = 0


## hair_field から消す前の毛 hair_ids を、中心 center へ吸い寄せる毛に加える (MAX_HAIRS 本まで、等間隔に選ぶ)
func add_hairs(hair_field: Node3D, hair_ids: PackedInt32Array, center: Vector3) -> void:
	var count: int = mini(hair_ids.size(), MAX_HAIRS - _starts.size())
	for index: int in range(count):
		var hair_id: int = hair_ids[floori(float(index * hair_ids.size()) / float(count))]
		var start: Transform3D = hair_field.get_hair_transform(hair_id)
		start.origin = _outside_body(start.origin - center, _starts.size())
		multimesh.set_instance_color(_starts.size(), hair_field.get_hair_color(hair_id))
		_starts.append(start)
	_apply()


## 時間を delta 秒進める
func advance(delta: float) -> void:
	if _starts.is_empty():
		return
	_elapsed += delta
	if _elapsed >= FLIGHT_SECONDS + STAGGER_SECONDS:
		restart()
		return
	_apply()


## 今見せている毛の本数
func get_flying_count() -> int:
	return multimesh.visible_instance_count


## 掃除ロボットの中心から見た毛の位置 offset を、同じ向きのまま本体の外へ離す。index で距離をばらつかせる
static func _outside_body(offset: Vector3, index: int) -> Vector3:
	var flat: Vector2 = Vector2(offset.x, offset.z)
	var spread: float = float(index % 7) / 6.0
	var radius: float = LookPrototypeRoom.ROBOT_RADIUS_M * lerpf(
		START_RADIUS_RATIO.x, START_RADIUS_RATIO.y, spread
	)
	# 中心の真下の毛は向きが決まらないため、番号ごとに回した向きにする
	var direction: Vector2 = (
		flat.normalized() if flat.length() > 0.001 else Vector2.from_angle(float(index))
	)
	var placed: Vector2 = direction * maxf(flat.length(), radius)
	return Vector3(placed.x, offset.y, placed.y)


## 吸い始めてからの秒数に合わせて、毛を動き出しの所から中心へ寄せる
func _apply() -> void:
	for index: int in range(_starts.size()):
		var delay: float = STAGGER_SECONDS * float(index % MAX_HAIRS) / float(MAX_HAIRS)
		var ratio: float = clampf((_elapsed - delay) / FLIGHT_SECONDS, 0.0, 1.0)
		# 近づくほど速くして、引き込まれて見えるようにする
		var pulled: float = ratio * ratio
		var start: Transform3D = _starts[index]
		var origin: Vector3 = start.origin * (1.0 - pulled) + Vector3.UP * ARC_M * sin(PI * ratio)
		var size: float = lerpf(START_SCALE, END_SCALE, pulled) if ratio < 1.0 else 0.0
		multimesh.set_instance_transform(
			index, Transform3D(start.basis * size, origin)
		)
	multimesh.visible_instance_count = _starts.size()
