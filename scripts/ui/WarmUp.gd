class_name WarmUp
extends Node
## 여는 순간의 멈춤을 줄인다: 권역이나 고을이 바뀌면 곧 쓸 그림을 한 장씩 뒤에서 미리 읽는다.
## 다음 그림은 앞 그림이 끝난 뒤에 부탁하고, 계산은 한 프레임에 하나만 한다.
## 큰 그림은 Assets.BIG_LIMITS 를 넘겨 서로 밀어내지 않을 만큼만 고른다.

const GAP := 4                       ## 일과 일 사이에 쉬는 프레임
const SHOPS := ["market", "market5"]  ## 배경 그림을 미리 읽는 가게(가장 자주 연다)

var host                              ## Main
var _jobs: Array = []                 ## 그림 경로(String) 또는 할 일(Callable)
var _region := ""
var _town := ""
var _hero := ""
var _party := ""
var _wait := 0


func _ready() -> void:
	set_process(DisplayServer.get_name() != "headless")


func _process(_delta: float) -> void:
	if host.title_active or host.in_battle:
		return
	_look()
	_look_party()
	if _jobs.is_empty() or not Assets._pending_loads.is_empty():
		return
	_wait -= 1
	if _wait > 0:
		return
	_wait = GAP
	var job: Variant = _jobs.pop_front()
	if job is Callable:
		(job as Callable).call()
	else:
		Assets.preload_async(String(job))


## 권역·고을·주인공이 바뀌었으면 할 일을 새로 적는다
func _look() -> void:
	var gs := GameState
	var town := gs.current_node if gs.inside_node else ""
	var hero := gs.class_id + gs.scenario_id
	if gs.current_region == _region and town == _town and hero == _hero:
		return
	var fresh := hero != _hero
	var moved := gs.current_region != _region
	_region = gs.current_region
	_town = town
	_hero = hero
	_jobs.clear()
	_party = ""  # 지운 목록에 있었을 수 있으니 다시 적는다(이미 읽은 그림은 건너뛴다)
	_jobs.append(Assets.hanji_path(_region))
	_jobs.append(MapRecord.land.bind(_region))
	if moved:
		var types := {}
		for n in DataDB.nodes_in(_region):
			types[String(n["type"])] = true
		for ty in types:
			_jobs.append(Assets.round_marker.bind(ty))
	if town != "":
		_town_jobs(town)
	if fresh:
		_jobs.append(Assets.ROOT + "portraits/expr/hero_mandeok_neutral.png" if gs.hero_name == "김만덕" else String(DataDB.get_row(gs.scenario_id).get("portrait", "")))
		for card in ["attack", "skill", "combo", "item", "special"]:  # 첫 싸움의 명령 카드
			_jobs.append(Assets.act_icon.bind(card))
		_jobs.append_array(BattleSheets.paths())


## 일행이 바뀌면 싸움에서 튀어나올 초상과 함께 쓰는 기술의 배경(두 장까지)을 읽는다
func _look_party() -> void:
	var gs := GameState
	var key := gs.class_id + str(gs.party)
	if key == _party:
		return
	_party = key
	_jobs.append(Assets.ROOT + "characters/hero_%s/attack.png" % gs.class_id)
	for cid in gs.party:
		_jobs.append(Assets.ROOT + "portraits/battle/%s.png" % cid)
	for sid in JointSystem.for_party(gs.party).keys().slice(0, 2):
		_jobs.append(JointSystem.bg_path(sid))


func _town_jobs(town: String) -> void:
	for d in CityScenes.districts(town):
		_jobs.append(String(d.get("bg", "")))
	for f in DataDB.get_row(town).get("facilities", []):
		if String(f) in SHOPS:
			var t := ShopShelf.theme_of(String(f))
			_jobs.append("res://assets/scenes/facility/%s.png" % t["bg"])
			_jobs.append(Assets.ROOT + "portraits/%s.png" % t["npc"])
			for row in DataDB.table("04_food_staples.json", "foods"):  # 가게를 열면 먹을 것이 먼저 보인다
				var regs: Array = row.get("regions", [])
				if regs.is_empty() or _region in regs:
					_jobs.append(Assets.item_icon.bind(String(row["id"])))
			break
	for id in GameState.inventory.keys():
		_jobs.append(Assets.any_icon.bind(String(id)))
