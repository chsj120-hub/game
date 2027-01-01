extends MinigameBase
## 4. 벽사 진언 타격 (제령 리듬 액션) — 4레인(D F J K)으로 떨어지는 방울/목탁 비트를 판정선에서 입력.
## 명중률 70% 이상 성공: 원혼 즉시 성불(비보스) 또는 적 공격력 50% 약화

const LANES := [KEY_D, KEY_F, KEY_J, KEY_K]
const LANE_LABEL := ["D 방울", "F 목탁", "J 징", "K 방울"]
const FALL_TIME := 1.6
const HIT_WINDOW := 0.14
const NEED_RATE := 0.7
var notes: Array = []   ## [{lane, t, state}] t=판정선 도달 시각, state 0 대기 1 명중 2 놓침
var elapsed := 0.0
var hits := 0
var judged := 0


func _setup() -> void:
	instruction = "떨어지는 비트가 판정선에 닿을 때 D·F·J·K 입력 — 명중률 %d%% 이상이면 제령 성공" % int(NEED_RATE * 100)
	var r := RandomNumberGenerator.new()
	if params.has("seed"):  # 유산별 변형: 같은 유산은 늘 같은 악보
		r.seed = int(params["seed"])
	else:
		r.randomize()
	var g0 := float(params.get("gap_min", 0.35))
	var g1 := maxf(g0 + 0.05, float(params.get("gap_max", 0.7)))
	var t := 1.8
	while t < time_limit - 1.0:
		notes.append({"lane": r.randi_range(0, 3), "t": t, "state": 0})
		t += r.randf_range(g0, g1)


func _tick(delta: float) -> void:
	elapsed += delta
	for n in notes:
		if n["state"] == 0 and elapsed - float(n["t"]) > HIT_WINDOW:
			n["state"] = 2
			judged += 1
	if judged >= notes.size():
		_end(_rate() >= NEED_RATE)


func _rate() -> float:
	return float(hits) / maxf(1.0, float(notes.size()))


func _on_timeout() -> bool:
	return _rate() >= NEED_RATE


func _gui_input(ev: InputEvent) -> void:
	if done or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var lane := LANES.find(ev.keycode)
	if lane < 0:
		return
	for n in notes:
		if n["state"] == 0 and n["lane"] == lane and absf(elapsed - float(n["t"])) <= HIT_WINDOW:
			n["state"] = 1
			hits += 1
			judged += 1
			break
	accept_event()


func _draw_game() -> void:
	var lane_w := 140.0
	var x0 := (size.x - lane_w * 4) / 2.0
	var top := 150.0
	var judge_y := size.y - 90.0
	_draw_paper(Rect2(x0 - 4, top + 14, lane_w * 4 + 2, judge_y - top + 16))
	for i in 4:  # 정간보처럼 한지에 칸줄
		if i > 0:
			draw_line(Vector2(x0 + i * lane_w - 3, top + 14), Vector2(x0 + i * lane_w - 3, judge_y + 30), Color("8a6a3a"), 2)
		draw_string(font, Vector2(x0 + i * lane_w, judge_y + 74), LANE_LABEL[i], HORIZONTAL_ALIGNMENT_CENTER, lane_w - 6, 24, UiKit.CREAM)
	for j in range(1, 8):
		var ly := lerpf(top + 14, judge_y, j / 8.0)
		draw_line(Vector2(x0 - 4, ly), Vector2(x0 + lane_w * 4 - 2, ly), Color(0.54, 0.42, 0.23, 0.35), 1)
	draw_line(Vector2(x0, judge_y), Vector2(x0 + lane_w * 4 - 6, judge_y), UiKit.RED, 5)
	for n in notes:
		if n["state"] != 0:
			continue
		var dt := float(n["t"]) - elapsed
		if dt > FALL_TIME:
			continue
		var y := judge_y - (dt / FALL_TIME) * (judge_y - top)
		var at := Vector2(x0 + n["lane"] * lane_w + lane_w / 2.0 - 3, maxf(y, top + 38))
		draw_circle(at, 24, Color("7a4d12"))
		draw_circle(at, 21, Color("edb93c"))
		draw_circle(at - Vector2(6, 7), 6, Color(1, 0.96, 0.78, 0.8))
	_draw_note("명중 %d / %d  (%.0f%%)" % [hits, notes.size(), _rate() * 100])
