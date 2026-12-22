extends SceneTree
## 확장 대사 줄 스키마(docs/대사_작성_지침.md) 런타임 검사
##  ① emotion → @표정, @표정이 있으면 그대로 · enemy:<id> 화자
##  ② reaction.sfx 별칭 → 28_audio 효과음 · anim 재생 · follow_up 표시
##  ③ illust.needed 인데 파일이 없으면 평소 화면(초상 보임)
##  ④ 상황별 대사: 미니게임 before / 전투 intro_banter 가 단계 장면 끝에 붙고, on_success 등은 대기열로
##  ⑤ 예시 서사(q_lore_jeju_dragon) 확장 줄이 실제 데이터에 들어 있음
## godot --headless --path . -s tests/dialogue_schema_test.gd   (실패 시 exit 1)

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[DLG] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var am = root.get_node("/root/AudioManager")

	# ①
	check(DS.line_who({"who": "hero", "emotion": "determined"}) == "hero@resolve", "emotion determined → hero@resolve")
	check(DS.line_who({"who": "hero@joy", "emotion": "sad"}) == "hero@joy", "@표정이 emotion 보다 우선")
	check(DS.line_who({"who": "npc:shaman:심방", "emotion": "neutral"}) == "npc:shaman:심방", "neutral 은 기본 초상")
	var en := String(root.get_node("/root/DataDB").table("12_enemies.json", "enemies")[0]["id"])
	var sp: Dictionary = DS.speaker("enemy:" + en)
	check(String(sp["base"]) == "enemy:" + en and String(sp["name"]) != "" and String(sp["role"]) == "enemy", "enemy:<id> 화자 이름·역할")

	# ②③ DialogueView 로 실제 재생
	check(DS.sfx_key("se_chime") == "discover_gong" and DS.sfx_key("coin") == "coin", "효과음 별칭 → 28_audio")
	var dv = load("res://scripts/ui/DialogueView.gd").new()
	root.add_child(dv)
	dv.start({"bg": gs.current_node, "lines": [
		{"line_id": "ln_01", "who": "npc:shaman:심방", "role_type": "npc", "text": "구슬 자리를 찾았소.", "emotion": "serious",
			"reaction": {"sfx": "se_chime", "anim": "nod", "follow_up": "심방이 방울을 흔든다."},
			"illust": {"needed": true, "illust_id": "ill_test_missing", "illust_prompt": "x"}},
		{"who": "hero", "text": "가 보겠습니다.", "emotion": "determined", "reaction": {"anim": "strike_pose"}}]})
	await process_frame
	check(am.last_sfx == "discover_gong", "첫 줄 효과음 재생(se_chime → discover_gong)")
	check(not dv.cg.visible and dv.busts.values().all(func(b): return b.visible), "일러스트 파일이 없으면 초상 화면 유지")
	dv._finish_typing()
	check(dv.follow_lbl.visible and "방울" in dv.follow_lbl.text, "follow_up 이 본문 아래 표시")
	dv._advance()
	await process_frame
	check(not dv.follow_lbl.visible, "다음 줄로 넘어가면 follow_up 숨김")
	dv._finish_typing()
	dv._advance()   # 끝 → finished
	await process_frame

	# ④ 단계 장면에 행동 직전 대사가 붙는다
	var stage := {"node": gs.current_node, "action": "minigame", "minigame": "mg_takbon", "text": "탁본을 떠 봅시다.",
		"minigame_dialogue": {"before": [{"who": "hero", "text": "먹을 고르게 펴겠습니다."}], "on_success": [{"who": "hero", "text": "선명합니다!"}]}}
	var events: Array = root.get_node("/root/DataDB").table("20_events.json", "events")
	var eid := String(events[0]["id"])
	var d: Dictionary = DS.from_stage(eid, stage)
	check(Array(d["lines"]).size() == 2 and String(d["lines"][1]["text"]) == "먹을 고르게 펴겠습니다.", "minigame_dialogue.before 가 단계 장면 끝에 붙음")
	var bstage := {"node": gs.current_node, "action": "battle", "text": "막아라!", "battle_dialogue": {"intro_banter": [{"who": "hero", "text": "물러서지 않겠습니다."}]}}
	check(Array(DS.from_stage(eid, bstage)["lines"]).size() == 2, "battle_dialogue.intro_banter 가 전투 직전 장면에 붙음")
	gs.dialogue_queue.clear()
	var ok_play: bool = DS.play_situational(stage, "minigame_dialogue", "on_success", gs.current_node, "t")
	check(ok_play and (gs.dialogue_queue.size() == 1 or main.dlg != null), "on_success 대사가 대기열에(또는 바로 재생)")
	check(not DS.play_situational(stage, "minigame_dialogue", "on_fail", gs.current_node, "t"), "없는 상황 대사는 건너뜀")
	gs.dialogue_queue.clear()

	# ⑤ 예시 데이터
	var nv: Dictionary = DS.narrative("q_lore_jeju_dragon")
	var ln0: Dictionary = nv.get("steps", [{}])[0].get("lines", [{}])[0]
	check(ln0.has("emotion") and ln0.has("reaction") and ln0.get("line_id", "") == "ln_05", "예시 서사 q_lore_jeju_dragon 동선 장면 확장 줄 반영")
	var intro: Array = nv.get("intro", {}).get("lines", [])
	check(intro.size() == 4 and String(intro[0].get("line_id", "")) == "ln_01" and nv.get("intro", {}).has("choices"), "원고(build_out) 도입 대사 반영 · 선택지 유지")
	var ln3: Dictionary = intro[2] if intro.size() > 2 else {}
	check("바위에 새긴 글" in DS.glossary_note(ln3), "쉬운 말 풀이(glossary_refs 마애명문)")
	check(DS.sfx_key("se_wind_chime") == "se_wind_chime" and DS.sfx_key("se_temple_bell") == "discover_gong" and DS.sfx_key("se_stone_step") == "step", "전용 se_* 직접 재생 · 미제작 se_* → 낱말로 비슷한 효과음")

	print("[DLG] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
