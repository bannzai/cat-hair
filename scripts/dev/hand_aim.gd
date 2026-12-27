extends RefCounted
## 検証と撮影で、一人称の目線を手の届く毛へ向ける手順。

## 屋敷レイアウト型スクリプト (表面の種類の定数を使う)
const MansionLayoutScript := preload("res://scripts/mansion/mansion_layout.gd")
## 表面と強化に合う、手でつまめる半径。
const HandRulesScript := preload("res://scripts/hand/hand_rules.gd")
## 毛から立つ位置までの水平距離 (m。手の届く距離より十分短く、足元の毛より少し先)
const STAND_DISTANCE_M: float = 0.9
## 猫の全身が収まり、ブラシが届く水平距離 (m)
const CAT_DISTANCE_M: float = 1.0
## 狙いを試す毛の本数の上限 (家具に遮られる毛を飛ばして次を試す)
const MAX_CANDIDATES: int = 40


## 床の毛を順に試し、プレイヤーをその毛から部屋の中心の向きへ STAND_DISTANCE_M 離れた所に立たせて目線を向ける。
## 画面中央の狙い (hand.aim_target) がその毛の表面に当たり、つまめる毛がある時、最も近い毛の ID を返す。見つからなければ -1
static func aim_at_floor_hair(tree: SceneTree, main: Node3D) -> int:
	return await _aim(tree, main, MansionLayout.SURFACE_FLOOR,
		HandRulesScript.grab_radius(MansionLayout.SURFACE_FLOOR, 0), 0, false)


## 検証する高さまで積もった床の毛のうち、照準から取れる 1 本を返す。
static func aim_at_floor_pile(tree: SceneTree, main: Node3D, min_height: float) -> int:
	return await _aim(
		tree, main, MansionLayout.SURFACE_FLOOR,
		HandRulesScript.grab_radius(MansionLayout.SURFACE_FLOOR, 0), 0, true, min_height)


## aim_at_floor_hair と同じ順に床の毛を試し、狙いの点から radius の中に毛が min_hairs 本以上ある所で止める
## (道具の検証用。毛の多い屋敷では、狙いの点にいちばん近い毛が試した 1 本と限らないため)。止めた毛の ID を返し、見つからなければ -1
static func aim_at_floor_hairs(tree: SceneTree, main: Node3D, radius: float, min_hairs: int) -> int:
	return await _aim(tree, main, MansionLayout.SURFACE_FLOOR, radius, min_hairs, false)


## 番号が surface_indices の表面 (家具の座面・スーツの前面・ニットの掛け布等) の毛を順に試し、その毛から水平に
## 4 方向 (面が縦なら面の外向きを先に) のどれかへ STAND_DISTANCE_M 離れた所に立たせて目線を向ける。画面中央の狙いが
## その毛の表面に当たり、その毛をつまめる時、その毛の ID を返す。見つからなければ -1
static func aim_at_surface_hair(tree: SceneTree, main: Node3D, surface_indices: Array[int]) -> int:
	var world: MansionWorld = main.get_node("MansionWorld")
	var player: FirstPersonPlayer = main.get_node("Player")
	var hand: HandController = main.hand
	var hair_field: Node3D = world.get_hair_field()
	var tried: int = 0
	for surface_idx: int in surface_indices:
		var surface: MansionLayout.SurfaceDef = world.get_surface_def(surface_idx)
		if surface == null:
			continue
		var outward: Vector3 = Vector3(surface.basis.y.x, 0.0, surface.basis.y.z)
		var directions: Array[Vector3] = [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
		# 面の法線の水平成分が 0.5 (水平から 30 度より立った面) を超えたら縦の面として外向きから先に試す。
		# 床・座面・天面 (水平成分 0) とスーツの前面 (1) を分ける中ほどの値
		if outward.length() > 0.5:
			directions.push_front(outward.normalized())
		for slot: int in range(hair_field.get_surface_visible_instance_count(surface_idx)):
			if tried >= MAX_CANDIDATES:
				return -1
			tried += 1
			var hair_id: int = hair_field.get_hair_id_at_slot(surface_idx, slot)
			var root: Vector3 = hair_field.get_hair_transform(hair_id).origin
			for direction: Vector3 in directions:
				# 立つ位置の足元は床の高さ (面の高さではない)
				player.set_spawn(
					Vector3(root.x, 0.0, root.z) + direction * STAND_DISTANCE_M, 0.0
				)
				await tree.physics_frame
				await tree.physics_frame
				player.look_at_point(root)
				await tree.physics_frame
				var target: Dictionary = hand.aim_target()
				if target.is_empty() or int(target["surface_index"]) != surface_idx:
					continue
				var near: PackedInt32Array = hair_field.find_hairs_near(
					surface_idx, target["point"], HandRulesScript.grab_radius(surface.surface_type, 0), 1
				)
				if near.size() == 1 and near[0] == hair_id:
					return hair_id
	return -1


## 最初の部屋の指定面で実際につまめる毛を照準に入れ、その ID を返す。床では最も急な見下ろし角に近づける。
## excluded の毛 (前に試して使えなかった毛) は候補にしない
static func aim_at_first_room_hair(
	tree: SceneTree, main: Node3D, surface_type: StringName,
	excluded: PackedInt32Array = PackedInt32Array(),
) -> int:
	return await _aim(
		tree, main, surface_type, HandRulesScript.grab_radius(surface_type, 0), 0, true, -INF, excluded
	)


## 目線を向けた後、届く範囲の輪が今の狙いに置き直されるまで待つ。上の aim_at_* は physics_frame で戻り、同じフレームの
## process_frame は輪を置く ToolController._process より先に出るため、その次の process_frame まで待つ
## (遅いフレームでは 1 フレームに physics_frame が何回も出て、目線を向けてから _process が 1 度も動かずに戻る)
static func wait_for_ring(tree: SceneTree) -> void:
	await tree.process_frame
	await tree.process_frame


## 毛を順に試して目線を向ける。min_hairs が 0 の時は狙った表面の手前の 1 本をつまめる所、
## 1 以上の時は radius の中に毛が min_hairs 本以上ある所で止め、試した毛の ID を返す (見つからなければ -1)
static func _aim(
	tree: SceneTree, main: Node3D, surface_type: StringName, radius: float,
	min_hairs: int, first_room: bool, min_height: float = -INF,
	excluded: PackedInt32Array = PackedInt32Array(),
) -> int:
	var world: MansionWorld = main.get_node("MansionWorld")
	var player: FirstPersonPlayer = main.get_node("Player")
	var hand: HandController = main.hand
	var hair_field: Node3D = world.get_hair_field()
	var room: MansionLayout.RoomDef = main.get_game_state().current_layout.rooms[0]
	var tried: int = 0
	for surface_idx: int in range(hair_field.get_surface_count()):
		var surface: MansionLayout.SurfaceDef = world.get_surface_def(surface_idx)
		if surface == null or surface.surface_type != surface_type:
			continue
		if first_room and surface.room_id != room.room_id:
			continue
		var slot_count: int = hair_field.get_surface_visible_instance_count(surface_idx)
		for slot: int in range(slot_count):
			if tried >= MAX_CANDIDATES:
				return -1
			var hair_id: int = hair_field.get_hair_id_at_slot(surface_idx, slot)
			var root: Vector3 = hair_field.get_hair_transform(hair_id).origin
			if root.y - surface.center.y < min_height or excluded.has(hair_id):
				continue
			tried += 1
			player.set_spawn(_stand_position(surface, root, first_room), 0.0)
			await tree.physics_frame
			await tree.physics_frame
			player.look_at_point(root)
			await tree.physics_frame
			var target: Dictionary = hand.aim_target()
			if target.is_empty() or int(target["surface_index"]) != surface_idx:
				continue
			var near: PackedInt32Array = hair_field.find_hairs_near(
				surface_idx, target["point"], radius, maxi(1, min_hairs)
			)
			if min_hairs <= 0 and near.size() == 1 and not excluded.has(near[0]):
				if hair_field.get_hair_transform(near[0]).origin.y - surface.center.y >= min_height:
					return near[0]
			if min_hairs > 0 and near.size() >= min_hairs:
				return hair_id
	return -1


## ソファは背もたれの反対側、縦の面は法線側から見る。床は家具の下を避けるため部屋の内側から試す
static func _stand_position(
	surface: MansionLayout.SurfaceDef, hair: Vector3, steep_floor: bool,
) -> Vector3:
	var direction: Vector3 = Vector3(surface.center.x - hair.x, 0.0, surface.center.z - hair.z)
	var distance: float = STAND_DISTANCE_M
	if surface.surface_type == MansionLayoutScript.SURFACE_SOFA:
		direction = surface.basis.z
	elif absf(surface.basis.y.y) < 0.01:
		direction = surface.basis.y
	elif steep_floor:
		# 真下に近い角度を保ちつつ、目線の水平成分が消えず向きが定まる 2 cm。
		distance = 0.02
	if direction.length_squared() < 0.0001:
		direction = Vector3.RIGHT
	return Vector3(hair.x, 0.0, hair.z) + direction.normalized() * distance


## 照準だけが遮られるように、カメラと対象の中間に置く検証用の衝突体。呼び出し側が回収する。
static func block_view(
	main: Node3D, camera_position: Vector3, target_point: Vector3
) -> StaticBody3D:
	var blocker: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, 0.3, 0.05)
	shape.shape = box
	blocker.add_child(shape)
	main.add_child(blocker)
	blocker.global_position = camera_position.lerp(target_point, 0.5)
	return blocker


## 猫 cat_id の周りの 4 方向を順に試し、CAT_DISTANCE_M 離れた所に立って猫の体の中心を見る。画面中央の狙いがその猫に
## 当たったら true
static func aim_at_cat(tree: SceneTree, main: Node3D, cat_id: StringName) -> bool:
	var player: FirstPersonPlayer = main.player
	for quarter: int in range(4):
		var center: Vector3 = main.automation.cat_centers()[cat_id]
		var away: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, PI * 0.5 * float(quarter))
		player.set_spawn(Vector3(center.x, 0.0, center.z) + away * CAT_DISTANCE_M, 0.0)
		await tree.physics_frame
		await tree.physics_frame
		player.look_at_point(center)
		await tree.physics_frame
		if main.tools.aimed_cat_id() == cat_id:
			return true
	return false
