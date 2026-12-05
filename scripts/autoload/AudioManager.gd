extends Node
## 전역 오디오 관리자 (BGM 크로스페이드 + SFX 풀 + Ambient).
## 카탈로그: data/28_audio.json. 음원 파일이 없어도 오류 없이 조용히 통과한다(헤드리스·개발 안전).

const SFX_POOL := 6

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_idx: int = 0
var _bgm_tween: Tween
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _ambient: AudioStreamPlayer
var _stream_cache: Dictionary = {}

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


func _load_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _stream_cache.has(path):
		return _stream_cache[path]
	var st: AudioStream = null
	if ResourceLoader.exists(path):
		st = load(path) as AudioStream
	_stream_cache[path] = st
	return st


func play_bgm(key: String, fade: float = 0.8) -> void:
	last_bgm = key
	if key == "" or key == current_bgm:
		return
	var entry: Dictionary = catalog().get("bgm", {}).get(key, {})
	if entry.is_empty():
		return
	current_bgm = key
	var st := _load_stream(String(entry.get("path", "")))
	if st == null:
		return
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


func stop_bgm(fade: float = 0.5) -> void:
	current_bgm = ""
	var cur := _bgm_players[_bgm_idx]
	if not cur.playing:
		return
	if fade > 0.0 and DisplayServer.get_name() != "headless":
		if _bgm_tween and _bgm_tween.is_valid():
			_bgm_tween.kill()
		_bgm_tween = create_tween()
		_bgm_tween.tween_property(cur, "volume_db", -45.0, fade)
		_bgm_tween.tween_callback(cur.stop)
	else:
		cur.stop()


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


func play_field_bgm() -> void:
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
	play_bgm("city")
