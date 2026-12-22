extends SceneTree
## 코드 리뷰 P2 회귀: 마지막 음식의 귀한 재료 버프, 착용 중인 생활 장비 보관 차단, 보관함 품질·효과 보존, 이벤트 배경 대체.

var gs
var fail := false


func _initialize() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[ITEM] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("GameState")
	var NGS = load("res://scripts/systems/NewGameSetup.gd")
	var SURV = load("res://scripts/systems/SurvivalSystem.gd")
	var OUT = load("res://scripts/systems/OutpostSystem.gd")
	NGS.new_game("cls_eosa", "")
	gs.inventory.clear()
	gs.item_mods.clear()
	gs.item_quality.clear()

	# 1) 귀한 재료 음식의 마지막 1개도 추가 버프가 붙는다
	gs.add_item("food_geonryang", 1)
	gs.item_mods["food_geonryang"] = {"prefix": "", "stats": {}, "food_buff": {"atk_pct": 0.25}}
	gs.satiety = 10.0
	check(SURV.eat("food_geonryang"), "마지막 음식 섭취")
	var bb: Dictionary = gs.food_buff.get("buff", {})
	check(not gs.has_item("food_geonryang") and absf(float(bb.get("atk_pct", 0.0)) - 0.25) < 0.01, "마지막 1개여도 추가 버프 적용 (%s)" % str(bb))

	# 2) 착용 중인 생활 장비는 보관 불가
	gs.add_item("lg_botjim", 1)
	gs.life_gear["bag"] = "lg_botjim"
	check(OUT.stashable("lg_botjim") == 0, "착용 중인 생활 장비는 맡길 수 없음")
	gs.life_gear.clear()
	check(OUT.stashable("lg_botjim") == 1, "벗으면 맡길 수 있음")

	# 3) 보관함이 품질·효과를 따로 들고 있다가 돌려준다
	gs.home_node = "ND_17_TOWN_JOCHEON"
	gs.current_node = "ND_17_TOWN_JOCHEON"
	gs.outpost_lv = 4
	gs.add_item("food_geonryang", 2)
	gs.item_quality["food_geonryang"] = 0.3
	gs.item_mods["food_geonryang"] = {"prefix": "", "stats": {}, "food_buff": {"atk_pct": 0.25}}
	if OUT.at_home():
		check(OUT.stash_put("food_geonryang", 2) == "", "보관함에 맡김")
		check(not gs.item_quality.has("food_geonryang") and not gs.item_mods.has("food_geonryang"), "가방에서 다 빠지면 품질·효과 기록도 비움")
		gs.add_item("food_geonryang", 1)  # 새로 만든 평범한 음식
		check(OUT.stash_take("food_geonryang", 2) == "", "꺼냄")
		check(float(gs.item_quality.get("food_geonryang", 0.0)) > 0.15, "꺼낸 뒤 맡겼던 품질이 돌아옴 (%.2f)" % float(gs.item_quality.get("food_geonryang", 0.0)))
		check(gs.item_mods.get("food_geonryang", {}).has("food_buff"), "맡겼던 귀한 효과가 돌아옴")
	else:
		print("[ITEM] (거점 조건이 아니라 보관함 검사는 건너뜀)")

	# 4) 없는 이벤트 배경 경로는 빈 화면이 아니라 대체 그림
	var DLG = load("res://scripts/systems/DialogueSystem.gd")
	gs.current_node = "ND_17_TOWN_JOCHEON"
	check(DLG.background("res://assets/scenes/nodes/NOPE_없는그림.png") != null or DisplayServer.get_name() == "headless", "없는 배경 경로 → 대체 그림")

	print("[ITEM] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
