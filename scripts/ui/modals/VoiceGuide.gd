class_name VoiceGuide
extends Button
## 도감의 [녹음 해설 듣기]. 국가유산청이 공개한 녹음을 누를 때 인터넷에서 받아 튼다(게임에 소리 파일을 넣지 않는다).
## 다시 누르거나 도감을 닫으면 멈춘다. 듣는 동안 배경 음악은 잠시 멈춘다.

const LIMIT_SEC := 15.0

var url := ""
var idle_text := ""
var _http: HTTPRequest
var _player: AudioStreamPlayer


func _ready() -> void:
	custom_minimum_size = Vector2(0, 64)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "국가유산청이 공개한 녹음 해설입니다. 인터넷 연결이 필요합니다"
	_http = HTTPRequest.new()
	_http.timeout = LIMIT_SEC
	_http.request_completed.connect(_on_loaded)
	add_child(_http)
	_player = AudioStreamPlayer.new()
	_player.finished.connect(stop)
	add_child(_player)
	pressed.connect(_toggle)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			stop())


## own: 바로 그 유산의 해설인가(아니면 관련 지정유산의 해설)
func setup(voice_url: String, own: bool) -> void:
	stop()
	url = voice_url
	idle_text = "녹음 해설 듣기" if own else "관련 유산 해설 듣기"
	text = idle_text
	visible = url != ""


func playing() -> bool:
	return _player.playing


func _toggle() -> void:
	if _player.playing or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		stop()
		return
	text = "불러오는 중…"
	if _http.request(url) != OK:
		_fail()


func _on_loaded(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() < 1000:
		_fail()
		return
	var s := AudioStreamMP3.new()
	s.data = body
	if s.get_length() <= 0.0:
		_fail()
		return
	_player.stream = s
	_player.play()
	AudioManager.hold_bgm(true)
	text = "해설 멈추기"


func _fail() -> void:
	text = "연결 안 됨 · 다시 듣기"
	GameState.note("녹음 해설을 불러오지 못했습니다. 인터넷 연결을 확인하고 다시 눌러 주세요.")


func stop() -> void:
	if _http == null:
		return
	_http.cancel_request()
	if _player.playing or _player.stream != null:
		_player.stop()
		_player.stream = null
		AudioManager.hold_bgm(false)
	text = idle_text
