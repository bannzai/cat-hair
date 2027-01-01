extends RefCounted
## 検証と撮影で、床の毛のある所の隣に毛の無い所を作る手順。


## 表面 surface_index の点 origin から reach (m) 以内の毛のうち、origin から向き direction (長さ 1) へ edge (m) より先に
## 根元のある毛を消す。残り本数の記録 (GameState) は変えないため、使い終わったら屋敷を組み直す
static func clear_beyond(
	hair_field: Node3D, surface_index: int, origin: Vector3, direction: Vector3, edge: float,
	reach: float
) -> void:
	for hair_id: int in hair_field.find_hairs_near(
		surface_index, origin, reach, hair_field.get_remaining_count()
	):
		var root: Vector3 = hair_field.get_hair_transform(hair_id).origin
		if (root - origin).dot(direction) > edge:
			hair_field.remove_hair(hair_id)
