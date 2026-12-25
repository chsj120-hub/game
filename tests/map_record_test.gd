extends SceneTree
## 지도 채우기와 고장 도장 점검: 권역마다 100%에 닿을 수 있는지, 보답이 한 번씩만 나가는지, 저장이 이어지는지
##   godot --headless --path . -s tests/map_record_test.gd

var _ok := 0
var _ng := 0


func _check(c: bool, name: String) -> void:
	if c:
		_ok += 1
	else:
		_ng += 1
		print("FAIL: ", name)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var gs = root.get_node("GameState")
	var db = root.get_node("DataDB")
	var MR = load("res://scripts/systems/MapRecord.gd")
	var RS = load("res://scripts/systems/RegionStamps.gd")
	main.in_battle = true
	gs.new_game("cls_eosa")
	var reg: String = gs.current_region
	var start: int = MR.percent(reg)
	_check(start >= 0 and start < 50, "처음에는 조금만 밝다 (%d%%)" % start)

	# 걸어서 닿는 칸이 있고, 그 칸의 둘레만 밟아도 모두 밝아진다
	var info := PackedStringArray()
	for r in db.regions():
		var id := String(r["id"])
		var l: Dictionary = MR.land(id)
		info.append("%s %d칸" % [r["name"], int(l["n"])])
		_check(int(l["n"]) > 200, "%s 걸어서 닿는 칸" % r["name"])
	print("걸어서 닿는 칸: ", ", ".join(info))

	# 울릉도와 바다는 셈에 들지 않는다
	var dim: Vector2i = MR._dims()
	var isl: Vector2 = db.node_pos("ND_04_ISLAND_ULLEUNGDOKDO") / MR.CELL
	_check(MR.land("MAP_04")["cells"][int(isl.y) * dim.x + int(isl.x)] == 0, "울릉도는 걸어서 닿는 땅이 아니다")

	# 절반과 완성 보답은 한 번씩
	gs.reveal_queue.clear()
	var money: int = gs.money
	var land: PackedByteArray = MR.land(reg)["cells"]
	var half_money := -1
	var last_pct: int = MR.percent(reg)
	for i in land.size():
		if land[i] == 1:
			MR.light(reg, Vector2((i % dim.x + 0.5) * MR.CELL, (i / dim.x + 0.5) * MR.CELL))
			var p: int = MR.percent(reg)
			_check(p >= last_pct, "백분율은 줄지 않는다") if p < last_pct else null
			last_pct = p
			if half_money < 0 and p >= 50:
				half_money = gs.money
	_check(half_money > money, "절반에서 노자를 받는다")
	_check(MR.percent(reg) == 100 and MR.complete(reg), "땅을 다 밟으면 100%")
	_check(gs.money > half_money, "완성에서 노자를 더 받는다")
	_check(gs.reveal_queue.filter(func(e): return e.get("kicker", "") == "지도 완성").size() == 1, "완성 장면은 한 번")
	var after: int = gs.money
	MR.light(reg, db.node_pos(gs.current_node))
	_check(gs.money == after, "완성 뒤에는 다시 받지 않는다")
	_check(RS.earned(reg) == 1, "지도 도장 하나")
	_check(RS.greeting(reg, 0) != "", "알아보는 인사말")
	var img: Image = MR.fog_image(reg, Color(1, 1, 1, 0.9))
	_check(img.get_pixel(2, 2).a == 0.0, "완성한 고장은 바다 안개까지 걷힌다")

	# 저장 왕복
	var text := JSON.stringify(gs.serialize_state())
	gs.new_game("cls_eosa")
	_check(MR.percent(reg) < 50, "새 게임은 다시 덮인다")
	gs.deserialize_state(JSON.parse_string(text))
	_check(MR.percent(reg) == 100 and RS.earned(reg) == 1, "불러오면 그대로")

	# 도장 넷: 유산·이야기·우호까지
	for r in db.regions():
		var s: Dictionary = RS.status(String(r["id"]))
		_check(int(s["heritage"]["need"]) > 0 and int(s["story"]["need"]) > 0, "%s 유산과 이야기 조건 (%d, %d)" % [r["name"], s["heritage"]["need"], s["story"]["need"]])
		_check(RS.TITLES.has(String(r["id"])), "%s 칭호" % r["name"])
	for h in db.heritage_list():
		if db.region_of_node(String(h.get("node", ""))) == reg:
			gs.heritage_state[h["id"]] = "donate"
	RS.check(reg)
	_check(RS.earned(reg) == 2, "유산 도장")
	for id in RS._region_stories(reg):
		gs.events_state[id] = {"status": "done"}
	RS.check(reg)
	_check(RS.earned(reg) == 3 and RS.dev_bonus(reg) == 1, "이야기 도장과 특산물 앞당김")
	gs.town_dev[String(root.get_node("Balance").province_of_region(reg)["capital"])] = 2
	RS.check(reg)
	RS.check(reg)
	_check(RS.earned(reg) == 4 and gs.flags["region_titles"].size() == 1, "네 개면 칭호 하나")
	var stamped: Array = load("res://scripts/ui/modals/StampMap.gd").marks().filter(func(x): return x["region"] == reg)
	_check(stamped.size() == 1 and stamped[0]["done"].count(true) == 4 and stamped[0]["name"] == RS.TITLES[reg], "도록의 도장 지도에도 네 개")

	# 지도 화면이 그려지는지
	main.map_modal.open()
	for i in 3:
		await process_frame
	main.map_modal.overworld = true
	main.map_modal._dirty = true
	for i in 3:
		await process_frame
	_check(main.map_modal.visible, "지도 화면")
	print("map_record_test 결과: %d 통과, %d 실패" % [_ok, _ng])
	quit(1 if _ng > 0 else 0)
