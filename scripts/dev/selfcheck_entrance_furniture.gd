extends RefCounted
## 玄関でつまむ対象の家具を検証する。


## 同じ家具が別の部屋や玄関の二巡目にもある配置で、入口側の机と壁掛けになる一着を確かめる。
static func run(checker: SceneTree, layout: MansionLayout) -> void:
	if layout.rooms.size() < 2:
		checker._check(false, "玄関と同じ配置順を比較できる 2 部屋以上の検証用屋敷がある")
		return
	var entrance: MansionLayout.RoomDef = layout.rooms[0]
	var original_weight: float = MansionBuilder.FLOOR_HAIR_WEIGHT
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.room_id == entrance.room_id:
			for preset: Dictionary in MansionBuilder.OBJECT_PRESETS:
				if preset["kind"] == obj.object_kind:
					original_weight += float(preset["weight"])
	var spread_weight: float = 0.0
	for surface: MansionLayout.SurfaceDef in layout.surfaces:
		if surface.room_id == entrance.room_id:
			spread_weight += surface.hair_weight
	checker._check(is_equal_approx(original_weight, spread_weight), "再配分で玄関全体の毛の重みを保つ")
	var found_jacket: bool = false
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.object_kind == MansionLayout.OBJECT_SUIT_RACK:
			if obj.room_id == entrance.room_id and not found_jacket:
				checker._check(obj.wall_mounted and obj.position.y > 0.0
					and obj.position.z < entrance.center.z and is_zero_approx(obj.rotation_y),
					"玄関の最初のスーツは奥の壁に持ち上げて掛ける")
				found_jacket = true
			else:
				checker._check(not obj.wall_mounted and is_zero_approx(obj.position.y),
					"別室と玄関の二着目以降のスーツは床に置く")
	checker._check(found_jacket, "玄関に壁掛けのスーツがある")
	# 玄関と、同じ並びの家具を持つ別室 (置かれた物の種類を部屋ごとに並べ、短い方の個数まで玄関と同じ並びになった部屋。
	# 物は部屋に 1 つずつ順に配るため、部屋によって物の数が 1 つ違う) で最初の机を比較する。並びは置かれた物から読み、
	# 物の種類を部屋に割り振る式を使わない
	var same_order_room: int = -1
	var entrance_kinds: Array[StringName] = _room_kinds(layout, 0)
	for room_index: int in range(1, layout.rooms.size()):
		var kinds: Array[StringName] = _room_kinds(layout, room_index)
		var common: int = mini(kinds.size(), entrance_kinds.size())
		if (
			kinds.has(MansionLayout.OBJECT_TABLE)
			and kinds.slice(0, common) == entrance_kinds.slice(0, common)
		):
			same_order_room = room_index
			break
	checker._check(same_order_room > 0, "玄関と同じ並びの家具を持つ別室がある")
	for room_index: int in [0, maxi(same_order_room, 0)]:
		var room: MansionLayout.RoomDef = layout.rooms[room_index]
		var found_table: bool = false
		for obj: MansionLayout.ObjectDef in layout.objects:
			if obj.room_id == room.room_id and obj.object_kind == MansionLayout.OBJECT_TABLE:
				checker._check((obj.position.z > room.center.z) == (room_index == 0),
					"同じ配置順の机は玄関だけ入口側へ寄せる")
				found_table = true
				break
		checker._check(found_table, "比較する部屋に机がある")


## 部屋 room_index に置かれた物の種類を、置いた順に並べて返す
static func _room_kinds(layout: MansionLayout, room_index: int) -> Array[StringName]:
	var kinds: Array[StringName] = []
	for obj: MansionLayout.ObjectDef in layout.objects:
		if obj.room_id == layout.rooms[room_index].room_id:
			kinds.append(obj.object_kind)
	return kinds
