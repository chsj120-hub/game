extends SceneTree
## 상점 거래창(장바구니) 검증: 담기만으로는 사지·팔지 않고, [결제하기]/[판매하기]로 한꺼번에 처리한다.

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[CART] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _btn(n: Node, text: String) -> Button:
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is Button and c.text == text:
			return c
		for k in c.get_children():
			stack.append(k)
	return null


func _find_market() -> String:
	for reg in ["MAP_02", "MAP_03", "MAP_07", "MAP_09", "MAP_10", "MAP_04", "MAP_08"]:
		for nd in root.get_node("/root/DataDB").nodes_in(reg):
			if "market" in nd.get("facilities", []) or "market5" in nd.get("facilities", []):
				return String(nd["id"])
	return ""


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var TS = load("res://scripts/systems/TradeSystem.gd")
	main._new_game("cls_merchant")
	await create_timer(0.3).timeout
	var mk := _find_market()
	check(mk != "", "장터가 있는 고을 존재")
	gs.current_node = mk
	gs.money = 5000
	main._open_shop("market")
	await process_frame
	var gm = main.grid_modal
	check(gm.visible and gm.mode == "shop", "상점 모달이 열림")
	var list: Array = TS.shop_list()
	var pick: Dictionary = {}
	for e in list:
		if String(e["lock"]) == "" and int(e["stock"]) >= 2 and gs.item_weight(String(e["id"])) <= 3.0:
			pick = e
			break
	check(not pick.is_empty(), "살 만한 물건이 있음")
	if pick.is_empty():
		quit(1)
		return
	var id := String(pick["id"])
	gm.sel = id
	gm.qty = 2
	gm.refresh()
	var m0: int = gs.money
	var c0: int = gs.count(id)
	var add := _btn(gm.detail, "거래창에 담기")
	check(add != null, "[거래창에 담기] 버튼이 있다(바로 사기 아님)")
	add.pressed.emit()
	await process_frame
	check(gs.money == m0 and gs.count(id) == c0, "담기만으로는 엽전·소지품이 변하지 않음")
	check(int(gm.cart_buy.get(id, 0)) == 2, "거래창에 2개 담김")
	var pay := _btn(gm.keeper, "결제하기")
	check(pay != null and not pay.disabled, "[결제하기] 버튼 활성")
	var tot: Dictionary = load("res://scripts/ui/modals/InventoryShop.gd").buy_totals(gm)
	check(int(tot["money"]) == int(pick["price"]) * 2, "총액 = 개당 × 2 (%d냥)" % int(tot["money"]))
	pay.pressed.emit()
	await process_frame
	check(gs.money == m0 - int(pick["price"]) * 2 and gs.count(id) == c0 + 2, "결제하면 한꺼번에 구입")
	check(gm.cart_buy.is_empty(), "결제 뒤 거래창이 비워짐")
	# 팔기
	gm.open_sell("market")
	await process_frame
	gm.sel = id
	gm.qty = 1
	gm.refresh()
	var m1: int = gs.money
	var add2 := _btn(gm.detail, "거래창에 담기")
	check(add2 != null, "팔기도 거래창에 담는 방식")
	if add2 != null:
		add2.pressed.emit()
		await process_frame
		check(gs.money == m1 and gs.count(id) == c0 + 2, "담기만으로는 팔리지 않음")
		var quote: int = TS.sell_quote(id, 1)
		var go := _btn(gm.keeper, "판매하기")
		check(go != null, "[판매하기] 버튼")
		if go != null:
			go.pressed.emit()
			await process_frame
			check(gs.count(id) == c0 + 1 and gs.money == m1 + quote, "판매하면 견적(%d냥)대로 받음" % quote)
	# 짐 경고 문구
	var w: Array = load("res://scripts/ui/modals/InventoryShop.gd").weight_warn(gs.carry_capacity() * 1.2)
	check(String(w[0]).find("과적") >= 0, "한도를 넘으면 과적 경고")
	# 도록(갤러리): 답사록·화첩 탭 항목이 만들어진다
	var CE = load("res://scripts/ui/modals/CodexEntries.gd")
	var groups: Array = CE.records(false)
	check(groups.size() >= 1 and not groups[0]["items"].is_empty(), "답사 도록: 《답사록》·화첩 갤러리 항목 생성 (%d묶음)" % groups.size())
	gm.close()
	quit(1 if fail else 0)
