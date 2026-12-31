class_name ProcessorWorkView
extends Node3D
## 毛の加工機 1 台が働いている様子。加工した時に本体が弾み、作った物と個数を上に出す。
## 次に加工する毛がある間は小さく揺れ続け、無ければ止まる。
## 作った物は GameState.hair_processed が渡す。時間は自分で進めず、BigToolSite が advance を呼ぶ

## 毛の加工機の計算 (作った物の表示名)
const ProcessingRulesScript := preload("res://scripts/economy/processing_rules.gd")
## 作った物の字を出す高さ (m)。漏斗に盛った毛の先 (床から約 0.9 m) の上
const POPUP_HEIGHT_M: float = 1.0
## 作った物の字を出しておく秒数。3 行を読める長さで、次の加工 (10 秒後) より前に消える
const POPUP_SECONDS: float = 3.0
## 加工した時に弾む秒数
const BOUNCE_SECONDS: float = 1.2
## 弾む時の、高さの伸び縮みの割合 (初めの大きさ)
const BOUNCE_RATIO: float = 0.14
## 弾む間に伸び縮みする回数
const BOUNCE_COUNT: float = 4.0
## 毛を待たせている間の揺れの角度 (rad)。隣の台 (すき間 0.1 m) に当たらない小ささ
const SHAKE_ANGLE: float = 0.022
## 毛を待たせている間に 1 秒に揺れる回数
const SHAKES_PER_SECOND: float = 4.0

## 次に加工する毛があるか (揺れ続けるか)
var has_work: bool = false
## 動かす加工機の本体。見た目を作り直すたびに BigToolSite が渡し直す
var body: Node3D = null
## 作った物の字
var popup: WorkPopup = WorkPopup.create(Vector3.UP * POPUP_HEIGHT_M, POPUP_SECONDS)
## 弾み始めてからの秒数 (弾んでいない時は BOUNCE_SECONDS)
var _bounce_elapsed: float = BOUNCE_SECONDS
## 揺れの時刻 (秒)
var _shake_seconds: float = 0.0


## 字を子に置く
func _init() -> void:
	add_child(popup)


## 作った物 products ({形: 個数}) を上に出し、本体を弾ませる。何も作らなかった時は何もしない
func show_products(products: Dictionary) -> void:
	if products.is_empty():
		return
	popup.pop(describe(products))
	_bounce_elapsed = 0.0


## 時間を delta 秒進め、本体を動かす
func advance(delta: float) -> void:
	popup.advance(delta)
	_bounce_elapsed = minf(BOUNCE_SECONDS, _bounce_elapsed + delta)
	_shake_seconds = _shake_seconds + delta if has_work else 0.0
	if not is_instance_valid(body):
		return
	var rest: float = 1.0 - _bounce_elapsed / BOUNCE_SECONDS
	var stretch: float = (
		BOUNCE_RATIO * rest * rest * sin(TAU * BOUNCE_COUNT * _bounce_elapsed / BOUNCE_SECONDS)
	)
	# 足元が原点なので、伸び縮みしても床から離れない。縦に縮む時は横へふくらませる
	body.scale = Vector3(1.0 - stretch * 0.5, 1.0 + stretch, 1.0 - stretch * 0.5)
	body.rotation.z = SHAKE_ANGLE * sin(TAU * SHAKES_PER_SECOND * _shake_seconds)


## 作った物を、高く売れる順に 1 行ずつ「人形 +20」の形にする
static func describe(products: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for form: StringName in ProcessingRulesScript.PRODUCT_NAMES:
		if int(products.get(form, 0)) > 0:
			lines.insert(
				0, "%s +%d" % [ProcessingRulesScript.PRODUCT_NAMES[form], int(products[form])]
			)
	return "\n".join(lines)
