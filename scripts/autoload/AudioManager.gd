extends Node
## 전역 오디오 관리자 (BGM 크로스페이드 + SFX 풀 + Ambient).
## 카탈로그: data/28_audio.json. 음원 파일이 없어도 오류 없이 조용히 통과한다(헤드리스·개발 안전).

const SFX_POOL := 6
const REGION_BGM := {
	"MAP_01": "region_gyeonggi", "MAP_02": "region_gyeonggi",
	"MAP_03": "region_gangwon", "MAP_04": "region_gangwon",
	"MAP_05": "region_chungcheong", "MAP_06": "region_chungcheong",
	"MAP_07": "region_jeolla", "MAP_08": "region_jeolla",
	"MAP_09": "region_gyeongsang", "MAP_10": "region_gyeongsang",
	"MAP_11": "region_hwanghae", "MAP_12": "region_hwanghae",
	"MAP_13": "region_pyeongan", "MAP_14": "region_pyeongan",
	"MAP_15": "region_hamgyeong", "MAP_16": "region_hamgyeong",
	"MAP_17": "field_jeju",
}
const FINAL_BOSS_IDS := ["en_samhan_imperial_dragon", "en_yeokcheon"]

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_idx: int = 0
var _bgm_tween: Tween
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _ambient: AudioStreamPlayer
var _stream_cache: Dictionary = {}
var _bgm_rot_idx: Dictionary = {}
var _active_bgm_path: String = ""

var current_bgm: String = ""
var last_bgm: String = ""
var last_sfx: String = ""


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"BGM"
		add_child(p)
		_bgm_players.append(p)
	for i in SFX_POOL:
		var s := AudioStreamPlayer.new()
		s.bus = &"SFX"
		add_child(s)
		_sfx_players.append(s)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = &"Ambient"
	add_child(_ambient)
	if Settings:
		Settings.apply_all()


func catalog() -> Dictionary:
	return DataDB.docs.get("28_audio.json", {})


const MAX_STREAM_CACHE := 48
var _stream_order: Array[String] = []


func _load_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _stream_cache.has(path):
		return _stream_cache[path]
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		st = load(path) as AudioStream
	_stream_cache[path] = st
	_stream_order.append(path)
	while _stream_order.size() > MAX_STREAM_CACHE:
		var old_p: String = _stream_order.pop_front()
		if old_p != _active_bgm_path:
			_stream_cache.erase(old_p)
	return st


func _available_bgm_paths(entry: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for p in entry.get("paths", []):
		var sp := String(p)
		if sp != "" and ResourceLoader.exists(sp) and not (sp in out):
			out.append(sp)
	var main_p := String(entry.get("path", ""))
	if main_p != "" and ResourceLoader.exists(main_p) and not (main_p in out):
		out.append(main_p)
	return out


func has_bgm_file(key: String) -> bool:
	var entry: Dictionary = catalog().get("bgm", {}).get(key, {})
	return not entry.is_empty() and not _available_bgm_paths(entry).is_empty()


func _resolve_bgm_key(key: String) -> String:
	var bgm_tbl: Dictionary = catalog().get("bgm", {})
	var cur := key
	for _i in 4:
		var entry: Dictionary = bgm_tbl.get(cur, {})
		if entry.is_empty():
			return ""
		if not _available_bgm_paths(entry).is_empty():
			return cur
		var fb := String(entry.get("fallback", ""))
		if fb == "" or fb == cur:
			return cur
		cur = fb
	return cur


func _pick_bgm_path(entry: Dictionary, key: String) -> String:
	var avail := _available_bgm_paths(entry)
	if avail.is_empty():
		return String(entry.get("path", ""))
	if avail.size() == 1:
		return avail[0]
	var idx := int(_bgm_rot_idx.get(key, 0)) % avail.size()
	_bgm_rot_idx[key] = idx + 1
	return avail[idx]


## 대화 장면 음악(sad·festival·tense·ghost). 그사이 마을·길 음악을 틀라는 말이 와도 덮지 않고 기억해 두었다가,
## 대화가 끝나면 end_scene_bgm 이 그 음악(없으면 전에 흐르던 음악)으로 돌려놓는다
var _scene_bgm := false
var _scene_back := ""


func scene_bgm(mood: String) -> void:
	if not _scene_bgm:
		_scene_back = last_bgm
	_scene_bgm = false
	play_situation_bgm(mood)
	_scene_bgm = true


func end_scene_bgm() -> void:
	if _scene_bgm:
		_scene_bgm = false
		play_bgm(_scene_back)


func play_bgm(key: String, fade: float = 0.8) -> void:
	if _scene_bgm:
		_scene_back = key
		return
	last_bgm = key
	if key == "":
		return
	var resolved := _resolve_bgm_key(key)
	if resolved == "":
		return
	var entry: Dictionary = catalog().get("bgm", {}).get(resolved, {})
	if entry.is_empty():
		return
	var avail := _available_bgm_paths(entry)
	var chosen_path := _pick_bgm_path(entry, resolved)
	if resolved == current_bgm and avail.size() <= 1 and chosen_path == _active_bgm_path:
		return
	current_bgm = resolved
	var st := _load_stream(chosen_path)
	if st == null:
		return
	_active_bgm_path = chosen_path
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = bool(entry.get("loop", true))
	var next_idx := 1 - _bgm_idx
	var cur := _bgm_players[_bgm_idx]
	var nxt := _bgm_players[next_idx]
	nxt.stream = st
	nxt.volume_db = -40.0 if fade > 0.0 else float(entry.get("volume_db", 0.0))
	nxt.play()
	var target_db := float(entry.get("volume_db", 0.0))
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if fade > 0.0 and DisplayServer.get_name() != "headless":
		_bgm_tween = create_tween().set_parallel(true)
		_bgm_tween.tween_property(nxt, "volume_db", target_db, fade)
		if cur.playing:
			_bgm_tween.tween_property(cur, "volume_db", -45.0, fade)
			_bgm_tween.chain().tween_callback(cur.stop)
	else:
		nxt.volume_db = target_db
		cur.stop()
	_bgm_idx = next_idx


func play_sfx(key: String, pitch_jitter: float = 0.04) -> void:
	last_sfx = key
	var entry: Dictionary = catalog().get("sfx", {}).get(key, {})
	if entry.is_empty():
		return
	var st := _load_stream(String(entry.get("path", "")))
	if st == null:
		return
	var p := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % SFX_POOL
	p.stream = st
	p.volume_db = float(entry.get("volume_db", 0.0))
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()


func hold_bgm(on: bool) -> void:
	for p in _bgm_players:
		p.stream_paused = on


func play_field_bgm() -> void:
	var rkey := String(REGION_BGM.get(GameState.current_region, ""))
	if rkey != "" and has_bgm_file(rkey):
		play_bgm(rkey)
		return
	if GameState.current_region == "MAP_17":
		play_bgm("field_jeju")
		return
	var season_keys := ["field_spring", "field_summer", "field_autumn", "field_winter"]
	play_bgm(season_keys[clampi(GameState.season(), 0, 3)])


func play_city_bgm() -> void:
	var row := DataDB.get_row(GameState.current_node)
	var t := String(row.get("type", ""))
	if t == "temple" or t == "shrine" or "_TEMPLE_" in GameState.current_node or "_SHRINE_" in GameState.current_node:
		play_bgm("temple")
		return
	play_bgm("city" if MarketEventSystem.active_fairs(GameState.current_node).is_empty() else "festival")  # 절기 장시가 열린 날


func play_boss_bgm(enemy_ids: Array) -> void:
	var is_final := false
	var is_ghost := false
	for eid in enemy_ids:
		var sid := String(eid)
		if sid in FINAL_BOSS_IDS:
			is_final = true
			break
		var k := String(DataDB.get_row(sid).get("kind", ""))
		if k in ["ghost", "yokai"]:
			is_ghost = true
	if is_final:
		play_bgm("boss_final")
	elif is_ghost:
		play_bgm("boss_ghost")
	else:
		play_bgm("boss")


func play_hero_bgm() -> void:
	var map := {"cls_merchant": "hero_merchant", "cls_eosa": "hero_eosa", "cls_dosa": "hero_dosa"}
	play_bgm(String(map.get(GameState.class_id, "story_calm")))


func play_situation_bgm(mood: String) -> void:
	if mood in ["sad", "festival", "camp", "tense", "ghost"]:
		play_bgm(mood)
	else:
		play_bgm("story_calm")
