class_name ReadAloud
extends RefCounted
## 글 읽어 주기: 컴퓨터에 들어 있는 한국어 목소리로 읽는다(게임에 소리 파일을 넣지 않고, 인터넷도 쓰지 않는다).
## 설정 [글 읽어 주기]를 켜면 대사·선택지·도감·유산 문답을 읽는다. 한국어 목소리가 없는 컴퓨터에서는 아무 일도 하지 않는다.

const SKIP_MARKS := "【】〔〕「」『』《》〈〉\"“”[]↳▶◀▼←→◆◇●○★☆■□※✕✓🔍"

static var last := ""   ## 마지막으로 읽으라고 넘긴 글(시험에서 본다)


static func voice() -> String:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return ""
	var v := DisplayServer.tts_get_voices_for_language("ko")
	return "" if v.is_empty() else String(v[0])


static func on() -> bool:
	return bool(Settings.get_value("read_aloud"))


## 설정이 켜져 있을 때만 읽는다. 앞서 읽던 글은 멈춘다
static func say(text: String) -> void:
	if on():
		speak(text)


## 설정과 상관없이 읽는다([글 읽어 주기] 단추). 목소리가 없으면 false
static func speak(text: String) -> bool:
	last = clean(text)
	var v := voice()
	if v == "" or last == "":
		return false
	var vol := int(round(100.0 * float(Settings.get_value("master_volume"))))
	DisplayServer.tts_speak(last, v, vol, 1.0, 1.0, 0, true)
	return true


static func stop() -> void:
	last = ""
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


static func speaking() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) and DisplayServer.tts_is_speaking()


## 읽으면 이상한 기호를 뺀다
static func clean(text: String) -> String:
	var out := text.replace(" · ", ", ").replace("·", " ")
	for ch in SKIP_MARKS:
		out = out.replace(ch, " ")
	var re := RegEx.new()
	re.compile("[ \\t]{2,}")
	return re.sub(out, " ", true).strip_edges()
