extends SceneTree
## 이름과 초상이 어긋난 인물 찾기: 할머니가 젊은 사내로, 아이가 어른으로 나오지 않는지 본다.
## 어긋나면 DialogueSystem.PORTRAIT_FIX 에 "역할:이름" 을 맞는 초상 아래 넣는다.

const WOMEN := ["granny", "gangwon_hwajeon", "market_girl", "haenyeo", "innkeeper", "peddler", "gisaeng", "sanggung", "shaman", "child_girl", "uinyeo",
	"arang", "danya", "domi_wife", "heohwangok", "kimjeongho_daughter", "kongjwi", "pyeonggang", "seonnyeo", "soli", "guide", "guide_boksun", "guide_soli",
	"seolmundae", "yeongdeung"]
const KIDS := ["child_boy", "child_girl", "seodang_kid", "seodong"]
const OLD_WOMAN := "(할머니|할망|할멈|할매|할미|노파|노마님)( |$)"
const WOMAN := "(할머니|할망|할멈|할매|할미|노파|어멈|어멍|어미|아낙|처녀|해녀|잠녀|며느리|새댁|색시|소녀|손녀|여인|아주머니|아지매|주모|마님|당골|만신|무녀)( |$)"
const KID := "(아이|동자|동자승|꼬마|소년|소녀)( |$)"
const NOT_KID := "아이 (엄마|어머니|아비)|(아이|동자|꼬마).*(할머니|할멈|어미)"

var fails := 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		fails += 1
		print("  FAIL ", msg)


func _re(p: String) -> RegEx:
	var r := RegEx.new()
	r.compile(p)
	return r


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var seen := {}
	var who := _re("npc:([a-z_0-9]+):([^\"@\\\\]+)")
	for f in DirAccess.get_files_at("res://data"):
		if f.ends_with(".json"):
			for m in who.search_all(FileAccess.get_file_as_string("res://data/" + f)):
				seen["%s:%s" % [m.get_string(1), m.get_string(2)]] = true
	for r in root.get_node("/root/DataDB").docs.get("25_townsfolk.json", {}).get("roles", []):
		seen["%s:%s" % [r["id"], r["name"]]] = true
	check(seen.size() > 1000, "인물을 읽지 못함 %d" % seen.size())
	var dup := {}
	for pid in DS.PORTRAIT_FIX:
		check(ResourceLoader.exists("res://assets/portraits/%s.png" % pid), "초상 파일 없음 " + pid)
		for k in DS.PORTRAIT_FIX[pid]:
			check(seen.has(k), "데이터에 없는 인물 " + k)
			check(not dup.has(k), "두 번 적힌 인물 " + k)
			dup[k] = true
	var woman := _re(WOMAN)
	var old := _re(OLD_WOMAN)
	var kid := _re(KID)
	var not_kid := _re(NOT_KID)
	for k in seen:
		var role := String(k).get_slice(":", 0)
		var nm := String(k).substr(role.length() + 1)
		var p: String = String(DS.npc_portrait_id(role, nm)).trim_prefix("npc_")
		if woman.search(nm):
			check(p in WOMEN, "여성인데 초상이 %s: %s" % [p, k])
		if old.search(nm):
			check(p in ["granny", "shaman", "innkeeper", "seolmundae", "yeongdeung"], "할머니인데 초상이 %s: %s" % [p, k])
		if kid.search(nm) and not not_kid.search(nm):
			check(p in KIDS or p == "market_girl", "아이인데 초상이 %s: %s" % [p, k])
	check(DS.speaker("npc:fisher:삼양 해녀 고 할망")["portrait"].resource_path.contains("npc_granny"), "고 할망 초상")
	check(DS.speaker("npc:farmer:심부름하는 아이 막봉@sad")["portrait"].resource_path.contains("npc_child_boy"), "막봉 초상")
	print("NPC PORTRAIT %s (%d명, 바꿈 %d)" % ["PASS" if fails == 0 else "FAIL %d" % fails, seen.size(), dup.size()])
	quit(1 if fails > 0 else 0)
