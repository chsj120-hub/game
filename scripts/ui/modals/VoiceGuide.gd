class_name VoiceGuide
extends Button
## 도감의 [녹음 해설 듣기]. 국가유산청이 공개한 녹음을 누를 때 인터넷에서 받아 튼다(게임에 소리 파일을 넣지 않는다).
## 녹음이 없는 항목에서는 [글 읽어 주기]가 되어 컴퓨터 목소리로 도감 글을 읽는다(ReadAloud.gd, 인터넷 필요 없음).
## 다시 누르거나 도감을 닫으면 멈춘다. 듣는 동안 배경 음악은 잠시 멈춘다.

const LIMIT_SEC := 15.0

var url := ""
var body_text := ""      ## 녹음이 없을 때 읽을 도감 글
var idle_text := ""
var reading := false     ## 컴퓨터 목소리로 도감 글을 읽는 중
var _mine := ""          ## 내가 읽으라고 넘긴 글(기호를 뺀 것). 다른 글이 끼어들면 ReadAloud.last 가 달라진다
var _read_no := 0        ## 몇 번째 읽기인가
var _held := false      ## 내가 배경 음악을 멈춰 두었는가
var _http: HTTPRequest
var _player: AudioStreamPlayer


func _ready() -> void:
	custom_minimum_size = Vector2(0, 64)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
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


## own: 바로 그 유산의 해설인가(아니면 관련 지정유산의 해설). page: 도감 글
func setup(voice_url: String, own: bool, page := "") -> void:
	stop()
	url = voice_url
	body_text = page
	if url != "":
		idle_text = "녹음 해설 듣기" if own else "관련 유산 해설 듣기"
		tooltip_text = "국가유산청이 공개한 녹음 해설입니다. 인터넷 연결이 필요합니다"
	else:
		idle_text = "글 읽어 주기"
		tooltip_text = "컴퓨터 목소리로 이 글을 읽어 줍니다"
	text = idle_text
	visible = url != "" or (body_text != "" and ReadAloud.voice() != "")
	if ReadAloud.on():  # 설정을 켜 두면 누르지 않아도 읽는다
		_read()


func playing() -> bool:
	return _player.playing


func _process(_delta: float) -> void:
	if _mine != "" and (ReadAloud.last != _mine or (reading and not ReadAloud.speaking())):
		stop()


func _hold(on: bool) -> void:
	if on != _held:
		_held = on
		AudioManager.hold_bgm(on)


func _read() -> void:
	if not ReadAloud.speak(body_text):
		return
	_mine = ReadAloud.last
	_hold(true)
	# 첫 소리가 나기까지 잠깐 걸린다. 그 사이에 끝난 것으로 보지 않는다
	_read_no += 1
	var no := _read_no
	get_tree().create_timer(0.5).timeout.connect(func():
		if no == _read_no:  # 그 사이 멈췄다 다시 켰으면 앞서 걸어 둔 시계는 무시한다
			reading = _mine != "" and ReadAloud.last == _mine)
	if url == "":
		text = "읽기 멈추기"


func _toggle() -> void:
	if url == "":
		if text == idle_text:
			_read()
		else:
			stop()
		return
	if _player.playing or _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		stop()
		return
	stop()  # 도감 글을 읽던 중이면 멈추고 녹음을 튼다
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
	_hold(true)
	text = "해설 멈추기"


func _fail() -> void:
	text = "연결 안 됨 · 다시 듣기"
	GameState.note("녹음 해설을 불러오지 못했습니다. 인터넷 연결을 확인하고 다시 눌러 주세요.")


func stop() -> void:
	if _http == null:
		return
	_http.cancel_request()
	if body_text != "" and ReadAloud.last == ReadAloud.clean(body_text):  # 내가 읽던 글만 멈춘다(대사를 끊지 않는다)
		ReadAloud.stop()
	_mine = ""
	reading = false
	if _player.playing or _player.stream != null:
		_player.stop()
		_player.stream = null
	_hold(false)
	text = idle_text
