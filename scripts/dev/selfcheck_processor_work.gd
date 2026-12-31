extends RefCounted
## 毛の加工機が台ごとに作る物の個数と、加工機の上に出す字の検証 (scripts/dev/selfcheck.gd から呼ぶ)

## 毛の加工機の計算
const ProcessingRulesScript := preload("res://scripts/economy/processing_rules.gd")
## 毛・加工品在庫データ型スクリプト
const HairStockScript := preload("res://scripts/data/hair_stock.gd")
## 面ごとの毛データ型スクリプト (色の定数を使う)
const SurfaceHairScript := preload("res://scripts/data/surface_hair.gd")
## 在庫の行の作り方
const SelfcheckToolsScript := preload("res://scripts/dev/selfcheck_tools.gd")

## 検証結果を記録する selfcheck の SceneTree 参照
var _checker: SceneTree = null


## 検証をすべて実行する
static func run_all(checker: SceneTree) -> void:
	var suite: RefCounted = load("res://scripts/dev/selfcheck_processor_work.gd").new()
	suite._checker = checker
	suite._check_products_by_machine()


## 検証結果を selfcheck 本体へ記録する
func _check(condition: bool, label: String) -> void:
	_checker._check(condition, label)


## 台ごとに作る物の個数が、色ごと・同じ列の前の台からの順に分かれ、合計が 1 回の加工で在庫に増える個数と同じか
func _check_products_by_machine() -> void:
	var stocks: Array[HairStock] = [
		SelfcheckToolsScript.make_stock(
			SurfaceHairScript.COLOR_WHITE, &"", HairStockScript.FORM_RAW, 8450
		),
		SelfcheckToolsScript.make_stock(
			SurfaceHairScript.COLOR_BLACK, &"", HairStockScript.FORM_RAW, 30
		),
	]
	var by_machine: Array[Dictionary] = ProcessingRulesScript.products_by_machine(stocks, 4)
	_check(
		by_machine
		== ([
			{HairStockScript.FORM_DOLL: 20},
			{HairStockScript.FORM_BALL: 1},
			{},
			{HairStockScript.FORM_DOLL: 1, HairStockScript.FORM_BALL: 2},
		] as Array[Dictionary]),
		"加工機 4 台は、白の 1 台目が人形 20・黒が毛玉 1・三毛は無し・白の 2 台目が残りで人形 1 と毛玉 2 を作る (実際: %s)"
		% str(by_machine),
	)
	var processed: Array[HairStock] = ProcessingRulesScript.process_once(stocks, 4)
	var mismatched: Array[String] = []
	for form: StringName in ProcessingRulesScript.PRODUCT_NAMES:
		var made: int = 0
		for products: Dictionary in by_machine:
			made += int(products.get(form, 0))
		var stocked: int = 0
		for stock: HairStock in processed:
			stocked += stock.count if stock.form == form else 0
		if made != stocked:
			mismatched.append("%s: %d / %d" % [form, made, stocked])
	_check(
		mismatched.is_empty(),
		"台ごとの個数の合計が、在庫に増える個数と同じ (合わない形: %s)" % str(mismatched),
	)
	_check(
		ProcessorWorkView.describe({HairStockScript.FORM_BALL: 1, HairStockScript.FORM_DOLL: 20})
		== "人形 +20\n毛玉 +1",
		"加工機の上の字は、作った物を高く売れる順に 1 行ずつ出す",
	)
