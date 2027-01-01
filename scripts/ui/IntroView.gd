class_name IntroView
extends Control
## 전체 화면 영상 — 인트로(22초)와 게임 중 컷신(8초 클립). 아무 곳이나 누르거나 Space·Enter·ESC 로 건너뛴다.
## 영상은 소리가 없어 장면이 바뀔 때 효과음을 낸다.

signal finished

const PATH := "res://assets/video/intro.ogv"
const CUES := [[0.3, "se_illust_chime_soft"], [7.2, "se_wind_chime"], [14.3, "se_drum_soft"]]  ## [초, 효과음]
const LENGTH := 22.1
const CLIP_DIR := "res://assets/video/"
const CLIP_LENGTH := 8.0
## 시나리오·진엔딩 대사의 일러스트 id → 이어서 틀 클립
const ILLUST_CLIPS := {
	"ill_nat_baekdu_halla_ch1": ["nat_baekdu_halla_ch1"],
	"ill_nat_baekdu_halla_ending": ["nat_baekdu_halla_ending", "end_dosa_a", "end_dosa_b", "epi_seeds"],
	"ill_nat_dokdo_ch1": ["nat_dokdo_ch1"],
	"ill_nat_dokdo_ending": ["nat_dokdo_ending"],
	"ill_nat_jangbogo_ch1": ["nat_jangbogo_ch1"],
	"ill_nat_jangbogo_ending": ["nat_jangbogo_ending"],
	"ill_nat_joun_ch1": ["nat_joun_ch1"],
	"ill_nat_joun_ending": ["nat_joun_ending", "end_mandeok_a", "end_mandeok_b", "epi_letter"],
	"ill_nat_tongsinsa_ch1": ["nat_tongsinsa_ch1"],
	"ill_nat_tongsinsa_ending": ["nat_tongsinsa_ending", "end_eosa_a", "end_eosa_b", "epi_seeds"],
}
## 전설 유물을 처음 발견할 때
const HERITAGE_CLIPS := {
	"her_002": "leg_seokguram", "her_n125": "leg_incense", "her_122": "leg_mireuksa",
	"her_004": "leg_hwaseong", "her_101": "leg_baekdu",
}
## 권역에 처음 들어설 때
const REGION_CLIPS := {
	"MAP_02": "reg_hanyang", "MAP_03": "reg_gangwon", "MAP_04": "reg_gangwon", "MAP_07": "reg_jeolla",
	"MAP_08": "reg_jeolla", "MAP_09": "reg_gyeongsang", "MAP_10": "reg_gyeongsang", "MAP_17": "reg_jeju",
	"MAP_05": "reg_chungcheong", "MAP_06": "reg_chungcheong", "MAP_11": "reg_hwanghae", "MAP_12": "reg_hwanghae",
	"MAP_13": "reg_pyeongan", "MAP_14": "reg_pyeongan", "MAP_15": "reg_hamgyeong", "MAP_16": "reg_hamgyeong",
}

## 세시풍속 퀘스트를 수락할 때 (한 번만)
const QUEST_CLIPS := {
	"q_daily_01_yagwang_shoes": "sesi_daeboreum", "q_daily_02_bureom_nut": "sesi_daeboreum",
	"q_daily_07_dano_swing": "sesi_dano", "q_art_03_gangneung_dano": "sesi_dano", "q_daily_27_gangwon_dano_mugwort_cake": "sesi_dano",
	"q_daily_06_chuseok_songpyeon": "sesi_chuseok", "q_art_07_jindo_ganggang": "sesi_chuseok",
	"q_daily_08_dongji_patjuk": "sesi_dongji", "q_adapt_17_patjuk_teamwork": "sesi_dongji",
}

static var current: IntroView

var video: VideoStreamPlayer
var _t := 0.0
var _cue := 0
var _cues: Array = []
var _length := LENGTH
var _queue: Array = []  ## 이어서 틀 클립 경로
var last_frame: Texture2D  ## 끝까지 본 영상의 마지막 장면(건너뛰면 null). 이어지는 그림과 겹쳐 넘길 때 쓴다


## 컷신 재생. once 를 주면 그 이름으로는 한 번만(설정 파일에 기록)
static func cutscene(names: Array, once := "") -> bool:
	if not is_instance_valid(current):
		return false
	var seen: Dictionary = Settings.get_value("clips_seen").duplicate()
	if once != "" and seen.has(once):
		return false
	if current.play_clips(names):
		if once != "":
			seen[once] = true
			Settings.set_value("clips_seen", seen)
		return true
	return false


func _ready() -> void:
	current = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # CanvasLayer 아래라 크기까지 맞춰야 화면을 덮는다
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	video = VideoStreamPlayer.new()
	video.set_anchors_preset(Control.PRESET_FULL_RECT)
	video.expand = true
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.finished.connect(_next)
	add_child(video)
	var skip := Button.new()
	skip.text = "건너뛰기 ▶▶"
	skip.position = Vector2(1660, 40)
	skip.size = Vector2(220, 60)
	skip.focus_mode = Control.FOCUS_NONE
	skip.pressed.connect(close)
	add_child(skip)
	hide()


## 영상이 없거나 화면이 없는 환경이면 false (부른 쪽이 바로 다음으로 넘어감)
func play() -> bool:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(PATH):
		return false
	_queue.clear()
	_start(PATH, CUES, LENGTH)
	return true


func play_clips(names: Array) -> bool:
	if DisplayServer.get_name() == "headless" or visible:
		return false
	var paths: Array = []
	for n in names:
		var p := CLIP_DIR + String(n) + ".ogv"
		if ResourceLoader.exists(p):
			paths.append(p)
	if paths.is_empty():
		return false
	var first: String = paths.pop_front()
	_queue = paths
	_start(first, [[0.3, "se_illust_chime_soft"]], CLIP_LENGTH)
	return true


func _start(path: String, cues: Array, length: float) -> void:
	_t = 0.0
	_cue = 0
	_cues = cues
	_length = length
	last_frame = null
	video.stream = load(path)
	show()
	move_to_front()
	video.play()


func _next() -> void:
	if _queue.is_empty():
		var tex := video.get_video_texture()
		var img := tex.get_image() if tex else null
		last_frame = ImageTexture.create_from_image(img) if img and not img.is_empty() else null
		close()
		return
	var path: String = _queue.pop_front()
	_start(path, [], CLIP_LENGTH)


## 건너뛰기 = 남은 클립까지 모두 닫음
func close() -> void:
	if not visible:
		return
	_queue.clear()
	hide()
	video.stop()
	video.stream = null
	finished.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _cue < _cues.size() and _t >= float(_cues[_cue][0]):
		AudioManager.play_sfx(String(_cues[_cue][1]), 0.0)
		_cue += 1
	if _t > _length + 1.5:  # 영상이 끝 신호를 주지 않아도 넘어감
		_next()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and _t > 0.6:  # 시작 버튼을 두 번 누른 것은 무시
		accept_event()
		close()


func _input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey):
		return
	get_viewport().set_input_as_handled()  # 영상 중에는 게임 단축키를 막는다
	if ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		close()
