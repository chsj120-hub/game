extends Node
## 설정(게임 진행과 별도 저장: user://settings.json) — 음량·화면·글자 크기·행군 속도·튜토리얼·편의 기능.
## 게임 세이브(user://save.json)와 분리되어, 새 게임·불러오기와 무관하게 유지된다.

const PATH := "user://settings.json"
const DEFAULTS := {
	"master_volume": 0.8,     ## 0~1 (Master 버스)
	"bgm_volume": 0.7,        ## 0~1 (BGM 버스가 있을 때)
	"sfx_volume": 0.8,        ## 0~1 (SFX 버스가 있을 때)
	"fullscreen": false,
	"quality": "normal",      ## normal | low — 낮음은 날씨 입자·햇살·흙먼지·움직이는 시작 배경을 끄고 지도 바탕을 간단히 그린다
	"max_fps": 0,             ## 초당 장면 수 한도 0(제한 없음) / 60 / 30
	"ui_scale": 1.0,         ## 0.9 / 1.0 / 1.1 — 기본 글자 크기 배율만(화면 배치는 1920×1080 고정 — [H2] 배율로 UI가 화면 밖에 잘리던 문제)
	"read_size": 1.0,         ## 1.0 / 1.2 / 1.4 — 이야기 글(대사·선택지·도감·유산 문답) 글자 배율. fs() 로 쓴다
	"read_aloud": false,      ## 컴퓨터 목소리로 이야기 글을 읽어 준다(ReadAloud.gd)
	"march_speed": 1.0,       ## 필드 행군 화면 속도 배율 0.75~1.5 (게임 시간·피로는 거리 기준이라 불변)
	"fast_forward": 3.0,      ## [빨리] 버튼 배속 2 / 3 / 4
	"battle_speed": 2,        ## 자동 전투 빠르기 1 / 2 / 4 / 0(바로). 전투 화면 왼쪽 위 단추로 바꾼다
	"tutorial": true,        ## 튜토리얼 안내 창 표시
	"tutorial_seen": {},      ## 읽고 닫은 안내 단계 id -> true (단계마다 처음 한 번만 표시)
	"intro_seen": false,      ## 인트로 영상을 한 번 봤는지 (시작 화면 [인트로 보기]로 다시 볼 수 있음)
	"clips_seen": {},         ## 한 번만 트는 컷신(권역 첫 진입·전설 유물) 본 기록
	"auto_eat": true,         ## 새 게임 기본값(배낭에서 언제든 전환)
	"confirm_substitute": "confirm",  ## 새 게임 기본 상위 재료 대체: off | confirm | auto
	"log_lines": 200,         ## 기록창 보관 줄 수
}

## 설정 메뉴 표시용: [키, 이름, 선택지(순환), 설명]
const OPTIONS := [
	["master_volume", "전체 음량", [0.0, 0.25, 0.5, 0.8, 1.0], "모든 소리의 크기"],
	["bgm_volume", "배경 음악", [0.0, 0.25, 0.5, 0.7, 1.0], "마을과 길, 싸움에서 흐르는 음악의 크기"],
	["sfx_volume", "효과음", [0.0, 0.25, 0.5, 0.8, 1.0], "단추·발걸음·싸움 소리의 크기"],
	["fullscreen", "전체 화면", [false, true], "창 모드 / 전체 화면"],
	["quality", "화면 품질", ["normal", "low"], "느린 컴퓨터에서는 [가볍게]로 두세요. 날씨·햇살 꾸밈과 움직이는 시작 배경을 끕니다"],
	["max_fps", "초당 장면 수", [0, 60, 30], "낮출수록 컴퓨터가 덜 뜨거워지고 배터리를 아낍니다. 30은 조금 덜 부드럽습니다"],
	["read_size", "이야기 글자 크기", [1.0, 1.2, 1.4], "대사·선택지·도감·유산 문답의 글자를 키웁니다"],
	["read_aloud", "글 읽어 주기", [false, true], "대사·선택지·도감·유산 문답을 컴퓨터 목소리로 읽어 줍니다"],
	["ui_scale", "메뉴 글자 크기", [0.9, 1.0, 1.1], "단추와 메뉴의 기본 글자 크기만 바꿉니다(창 배치는 그대로)"],
	["march_speed", "행군 화면 속도", [0.75, 1.0, 1.25, 1.5], "걷는 화면 속도만 바뀝니다(게임 시간·피로는 거리 기준)"],
	["fast_forward", "[빨리] 배속", [2.0, 3.0, 4.0], "대시보드 [빨리] 버튼의 배속"],
	["battle_speed", "자동 전투 빠르기", [1, 2, 4, 0], "자동 전투가 도는 속도. 전투 화면 왼쪽 위 단추로도 바꿉니다"],
	["tutorial", "튜토리얼 안내", [true, false], "화면 위쪽 안내 창(단계마다 처음 한 번)"],
	["auto_eat", "자동 섭취(새 게임)", [true, false], "포만 30 아래에서 배낭 음식 자동 섭취"],
	["confirm_substitute", "상위 재료 대체(새 게임)", ["confirm", "auto", "off"], "확인 = 2등급 이상 높은 재료가 쓰일 때 묻기"],
	["log_lines", "기록창 보관 줄 수", [100, 200, 500], "오래된 기록부터 지웁니다"],
]

var data: Dictionary = {}

signal changed(key: String)


func _ready() -> void:
	load_settings()
	apply_all()


func get_value(key: String):
	return data.get(key, DEFAULTS.get(key))


## 이야기 글자 크기: 설정 [이야기 글자 크기]를 곱한 값
func fs(base: int) -> int:
	return int(round(base * clampf(float(get_value("read_size")), 1.0, 1.4)))


## 화면 품질을 [가볍게]로 두었는가
func low() -> bool:
	return String(get_value("quality")) == "low"


func set_value(key: String, v) -> void:
	data[key] = v
	save_settings()
	apply(key)
	changed.emit(key)


## 선택지 순환(설정 메뉴 버튼)
func cycle(key: String) -> void:
	for o in OPTIONS:
		if o[0] == key:
			var opts: Array = o[2]
			var i := opts.find(get_value(key))
			set_value(key, opts[(i + 1) % opts.size()])
			return


func label(key: String) -> String:
	var v = get_value(key)
	match typeof(v):
		TYPE_BOOL:
			return "켜짐" if v else "꺼짐"
		TYPE_FLOAT:
			if key.ends_with("volume"):
				return "%d%%" % int(round(float(v) * 100))
			return "×%.2f" % float(v)
	if key == "confirm_substitute":
		return {"confirm": "확인", "auto": "자동", "off": "끔"}.get(String(v), String(v))
	return str(v)


func reset() -> void:
	data = DEFAULTS.duplicate(true)
	save_settings()
	apply_all()


func load_settings() -> void:
	data = DEFAULTS.duplicate(true)  # [M3] tutorial_seen 같은 중첩 사전이 DEFAULTS 와 공유되지 않게
	if not FileAccess.file_exists(PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(d) == TYPE_DICTIONARY:
		for k in d.keys():
			if not DEFAULTS.has(k):
				continue
			match typeof(DEFAULTS[k]):  # [M3] JSON 은 숫자를 float 로 돌려줌 → 기본값 타입으로 되돌림
				TYPE_INT:
					if typeof(d[k]) in [TYPE_INT, TYPE_FLOAT]:
						data[k] = int(d[k])
				TYPE_FLOAT:
					if typeof(d[k]) in [TYPE_INT, TYPE_FLOAT]:
						data[k] = float(d[k])
				TYPE_BOOL:
					if typeof(d[k]) == TYPE_BOOL:
						data[k] = bool(d[k])
				TYPE_DICTIONARY:
					if typeof(d[k]) == TYPE_DICTIONARY:
						data[k] = (d[k] as Dictionary).duplicate(true)
				TYPE_STRING:
					if typeof(d[k]) == TYPE_STRING:
						data[k] = String(d[k])
				_:
					if typeof(d[k]) == typeof(DEFAULTS[k]):
						data[k] = d[k]


func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func apply_all() -> void:
	for k in DEFAULTS.keys():
		apply(k)


func apply(key: String) -> void:
	match key:
		"master_volume", "bgm_volume", "sfx_volume":
			var bus: String = {"master_volume": "Master", "bgm_volume": "BGM", "sfx_volume": "SFX"}[key]
			var idx := AudioServer.get_bus_index(bus)
			if idx >= 0:
				var v := float(get_value(key))
				AudioServer.set_bus_mute(idx, v <= 0.001)
				AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))
		"fullscreen":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if get_value(key) else DisplayServer.WINDOW_MODE_WINDOWED)
		"max_fps":
			if DisplayServer.get_name() != "headless":
				Engine.max_fps = int(get_value(key))
		"ui_scale":  # [H2] content_scale_factor 는 쓰지 않음(절대 좌표 UI가 화면 밖으로 잘려 설정 창에 못 돌아오던 소프트락)
			var sc := clampf(float(get_value(key)), 0.9, 1.1)
			if sc != float(get_value(key)):
				data[key] = sc  # 옛 설정(1.15·1.3)은 1.1 로
			if get_tree() and get_tree().root:
				get_tree().root.content_scale_factor = 1.0
			for th in [ThemeDB.get_default_theme(), get_tree().root.theme if get_tree() else null]:
				if th:
					th.default_font_size = int(round(21 * sc))
