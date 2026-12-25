class_name FacilitySystem
extends RefCounted
## 완전판 5장 거점 시설 독립 모달의 '행동 목록'과 시설 전용 서비스.
## UI(FacilityModal)는 actions(facility) 결과로 버튼을 만들고, 선택된 action id 를 Main 으로 라우팅한다.

const NAMES := {"gwana": "관아", "jumak": "주막", "gaekju": "객주(막사)", "market": "상설시장", "market5": "5일장", "forge": "대장간",
	"forge_basic": "촌 대장간", "bookstore": "서점·학관", "yakbang": "약방", "hyeminseo": "혜민서", "yakryeongsi": "약령시",
	"antique": "골동상", "black_market": "암시장", "hyanggyo": "향교", "restaurant": "식당", "gongbang": "공방", "carpenter": "목공소",
	"yeokcham": "역참", "temple": "명찰", "bath": "온천탕", "checkpoint": "관문 검문소", "drill": "병영", "bounty": "현상수배 방",
	"beacon": "봉수대", "luxury": "고급상점", "scenic": "절경", "investigate": "유적 조사", "hazard": "위험 고개", "ferry": "나루터", "rematch": "결전지"}

## 시설을 열었을 때 맨 위에 보이는 한 줄 설명 — 왜 여기 가는지 알려 준다
const DESC := {
	"gwana": "고을 관아. 관아 의뢰(퀘스트)를 받고, 현상수배를 확인하고, 신분(품계) 승급을 신청합니다.",
	"jumak": "주막. 여기서 쉬고(피로·체력 회복), 소문을 듣고, 여정을 기록(저장)합니다.",
	"gaekju": "객주. 장삿길 거점입니다. 짐을 맡아 나르는 무역 의뢰를 받고, 물건을 사고팝니다.",
	"restaurant": "식당. 따뜻한 밥을 사 먹어 포만과 기운을 채웁니다.",
	"market": "상설시장. 식료품·재료를 사고 가진 물건을 팝니다. 특산물은 원산지에서 쌉니다.",
	"market5": "5일장. 닷새마다 서는 장터. 사고팔기와 지방 특산 구경을 합니다.",
	"forge": "대장간. 무기·방어구를 사고, 가진 장비를 강화합니다.",
	"forge_basic": "시골 대장간. 간단한 연장과 장비를 손봅니다.",
	"gongbang": "공방. 재료를 모아 물건을 만들고(제작) 장비를 다듬는 솜씨 좋은 장인의 일터입니다.",
	"carpenter": "목공소. 나무 재료로 만드는 물건과 수레·연장을 다룹니다.",
	"yakbang": "약방. 약재와 상비약을 사고 병든 몸을 치료합니다.",
	"hyeminseo": "혜민서. 나라에서 세운 의료원. 병을 고치고 약재를 구합니다.",
	"yakryeongsi": "약령시. 약재 장터. 귀한 약초를 사고팝니다.",
	"bookstore": "서점·학관. 책을 읽어 지식 경험(학문 숙련)을 쌓습니다.",
	"hyanggyo": "향교. 유학을 공부하고 유물을 봉납하는 곳입니다.",
	"ferry": "나루터. 강과 바다를 건너는 배를 탑니다. 바닷가 항구에서는 내 배도 살 수 있습니다.",
	"yeokcham": "역참. 말을 바꿔 타고, 이 고장과 이웃 고장의 다른 역참으로 빠르게 이동합니다.",
	"temple": "절. 쉬며 기도하고 공부합니다. 스님들의 이야기도 듣습니다.",
	"antique": "골동상. 모은 유물을 팔아 돈으로 바꿉니다.",
	"black_market": "암시장. 구하기 어려운 물건을 은밀히 거래합니다.",
	"bounty": "현상수배 방. 수배된 무리를 잡는 일거리가 붙어 있습니다.",
	"drill": "병영. 군사 훈련으로 함께하는 동료를 단련시킵니다.",
	"checkpoint": "관문 검문소. 지나가는 길목의 사정을 알려 줍니다.",
	"bath": "온천탕. 몸을 담가 피로를 풉니다.",
	"luxury": "고급상점. 귀한 진상품과 사치품을 파는 큰 가게입니다.",
}

const REMATCH_DAYS := 30  ## 보스 재전 간격(일)


## 화면에 보일 시설 이름(고급상점은 도시마다 다름)
static func name_of(fac: String) -> String:
	if fac == "luxury":
		return ShopSupply.luxury_name(GameState.current_node)
	if fac == "waegwan":
		return "포구 진귀 물산"
	if fac == "homestead":
		return OutpostSystem.building_name()
	if fac == "scenic" and TravelogueSystem.is_historic(GameState.current_node):
		return "사적"
	if fac == "investigate" and not _heritage_known_here():
		return "산길 어귀"  # 유적은 아직 모르고 산에 오를 수만 있는 곳
	return String(NAMES.get(fac, fac))


static func facilities_here() -> Array:
	var raw: Array = DataDB.get_row(GameState.current_node).get("facilities", [])
	if OutpostSystem.at_home() and not ("homestead" in raw):  # 1장 뒤 세운 거점 건물은 시작 고을에만 있다(맨 앞)
		raw = ["homestead"] + raw
	if not ("rematch" in raw or "investigate" in raw):
		return raw
	var out := []
	for f in raw:
		if String(f) == "rematch" and not rematch_known():
			continue  # 맞붙은 적 없는 결전지는 드러나지 않는다
		if String(f) == "investigate" and not _heritage_known_here() and MountainSystem.at(GameState.current_node).is_empty():
			continue  # 소문·지식·퀘스트로 알기 전엔 유적 조사 칸도 없다
		out.append(f)
	return out


## 이 거점이 끝자리인 결전을 한 번이라도 치렀는가
static func rematch_known() -> bool:
	var gs := GameState
	for inst in DataDB.table("17_instances.json", "instances"):
		var rt: Array = inst.get("route", [])
		if inst.has("boss") and not rt.is_empty() and String(rt[-1]) == gs.current_node:
			if ("q_" + String(inst["id"])) in gs.completed_quests or gs.flags.get("boss_cleared_" + String(inst["id"]), false):
				return true
	return false


static func _heritage_known_here() -> bool:
	var st: Dictionary = HeritageSystem.status_at(GameState.current_node)
	return not (Array(st["open"]).is_empty() and Array(st["done"]).is_empty())


## [{id, text, hint, disabled}]
## 받침이 있으면 "과", 없으면 "와"
static func _wa(s: String) -> String:
	if s == "":
		return "와"
	var c := s.unicode_at(s.length() - 1)
	if c < 0xAC00 or c > 0xD7A3:
		return "와"
	return "과" if (c - 0xAC00) % 28 != 0 else "와"


static func actions(fac: String) -> Array:
	var gs := GameState
	var out := []
	if fac == "homestead":
		_actions_homestead(gs, out)
	elif fac in ["rematch", "luxury", "gwana", "jumak"]:
		_actions_city_core(fac, gs, out)
	elif fac in ["gaekju", "market", "market5", "forge", "forge_basic", "gongbang", "carpenter", "bookstore", "yakbang", "hyeminseo", "yakryeongsi", "restaurant"]:
		_actions_trade_craft(fac, gs, out)
	else:
		_actions_study_field(fac, gs, out)
	return out


static func _actions_city_core(fac: String, gs, out: Array) -> void:
	match fac:
		"rematch":
			for inst in DataDB.table("17_instances.json", "instances"):
				var rt: Array = inst.get("route", [])
				if not inst.has("boss") or rt.is_empty() or String(rt[-1]) != gs.current_node:
					continue
				var bname := DataDB.display_name(String(inst["boss"]))
				if not (("q_" + String(inst["id"])) in gs.completed_quests or gs.flags.get("boss_cleared_" + String(inst["id"]), false)):
					out.append({"id": "none", "text": "%s — 아직 맞설 수 없다" % bname, "disabled": true, "hint": "[탐색] %s 퀘스트를 먼저 완수하세요" % String(inst["name"])})
					continue
				var last := int(gs.flags.get("rematch_" + String(inst["id"]), -9999))
				var left: int = REMATCH_DAYS - (int(gs.day()) - last)
				out.append({"id": "rematch:" + String(inst["id"]), "text": "%s%s 다시 겨룬다" % [bname, _wa(bname)], "disabled": left > 0,
					"hint": ("%d일 뒤 다시 나타납니다" % left) if left > 0 else (String(inst.get("rematch_line", "")) + " · 재료를 노릴 수 있습니다(확률)").lstrip(" ·")})
		"luxury":
			out.append({"id": "shop", "text": "귀한 물건 보기", "hint": "도시를 키울수록 더 들어옵니다"})
		"gwana":
			var pa: bool = gs.promotion_available()
			out.append({"id": "promote", "text": "신분 승급 심사", "disabled": not pa,
				"hint": "Rank %d 심사 가능" % (gs.rank + 1) if pa else "명성 %d/%d" % [gs.reputation, Balance.rank_threshold(mini(gs.rank + 1, Balance.max_rank()))]})
			out.append({"id": "heritage_pending", "text": "유물 봉납", "hint": "가진 유물 %d점" % HeritageSystem.pending().size()})
			out.append({"id": "gwana_doc", "text": "조정 공문 수령(전령 퀘스트)", "hint": "권역 내 2노드"})
			out.append({"id": "quest_board", "text": "관아 의뢰 게시판 (추천·청부)", "hint": "%d건" % (RouteQueue.board_quests(gs.current_node, "gwana").size() + SideSystems.board_commissions_for("gwana").size())})
			out.append({"id": "bounty_board", "text": "포도청 현상수배지", "hint": "%d건" % gs.bounties.size()})
			out.append({"id": "takbon", "text": "대동여지도 판목 탁본 인출", "hint": SideSystems.takbon_can()})
			out.append({"id": "seasonal", "text": "세시풍속 참여 (%s)" % gs.solar_term(), "hint": SideSystems.seasonal_available()})
		"jumak":
			out.append({"id": "rumor", "text": "주막 손님에게 소문 듣기", "hint": "1시간 · 소문 %d/%d" % [RouteQueue.active_rumor_count(), RouteQueue.max_rumor_active()]})
			out.append({"id": "quest_board", "text": "주막 의뢰 게시판 (추천·청부)", "hint": "%d건" % (RouteQueue.board_quests(gs.current_node, "jumak").size() + SideSystems.board_commissions_for("jumak").size())})
			out.append_array(PassSystem.news_action())
			out.append({"id": "inn", "text": "온돌방 숙박(피로 완전 회복)", "hint": "여정 자동 기록" if gs.can_save_here() == "" else ""})
			var se: String = gs.can_save_here()
			out.append({"id": "save", "text": "여정 기록(저장)", "disabled": se != "", "hint": se})
			out.append({"id": "load", "text": "여정 불러오기", "disabled": se != "" or not gs.has_save(), "hint": se})
			out.append({"id": "shop", "text": "조리서 사기", "hint": "사서 읽어 익히면 제작법이 등록됩니다"})
			out.append({"id": "craft", "text": "가마솥 조리", "hint": "익힌 조리법으로 요리"})
			out.append({"id": "give_gift", "text": "동료에게 선물 건네기", "disabled": gs.companions.is_empty(),
				"hint": "동료가 없습니다" if gs.companions.is_empty() else "선물/특산물로 친밀도 상승 (동료당 일 1회)"})
			if String(DataDB.get_row(gs.current_node).get("type", "")) == "city":
				var perf_used := _used_today("city_perform")
				out.append({"id": "city_perform", "text": "거리·누각 풍류 공연 (일 1회)", "disabled": perf_used,
					"hint": "오늘 공연 완료" if perf_used else "2시간 · 피로+12 · 엽전·명성·예(藝)+32"})
			out.append({"id": "barracks", "text": "별채 막사(동료 보관·동행 편성)", "hint": "%d/%d" % [gs.barracks.size(), CompanionSystem.barracks_slots()]})
			out.append({"id": "outpost", "text": "거점 파견소", "hint": OutpostSystem.menu_hint()})
			if HomesteadDepot.trace_class() != "":
				var tu := HomesteadDepot.trace_used_today()
				out.append({"id": "home_trace", "text": "선대 거점의 흔적 둘러보기", "disabled": tu, "hint": "오늘 이미 살펴봄" if tu else "하루 한 번 · 곳간 물자"})
			out.append({"id": "seasonal", "text": "세시풍속 참여 (%s)" % gs.solar_term(), "hint": SideSystems.seasonal_available()})


## 거점 건물: 주막(쉬기·저장·요리·소문·선물) + 막사·파견 + 보관함·진열실 + 단계별 장터 편의
static func _actions_homestead(gs, out: Array) -> void:
	var st := OutpostSystem.building_stage()
	out.append({"id": "inn", "text": "방에서 푹 쉬기(피로 완전 회복)", "hint": "여정 자동 기록" if gs.can_save_here() == "" else ""})
	if HomesteadLife.report_due() > 0:
		out.insert(0, {"id": "home_report", "text": "★ 거점 보고 (%d장)" % HomesteadLife.report_due(), "hint": "소식을 전하면 명성과 보관함 칸이 늘어납니다"})
	var se: String = gs.can_save_here()
	out.append({"id": "save", "text": "여정 기록(저장)", "disabled": se != "", "hint": se})
	out.append({"id": "load", "text": "여정 불러오기", "disabled": se != "" or not gs.has_save(), "hint": se})
	out.append({"id": "craft", "text": "가마솥 조리", "hint": "익힌 조리법으로 요리"})
	out.append({"id": "shop", "text": "조리서 사기", "hint": "사서 읽어 익히면 제작법이 등록됩니다"})
	out.append({"id": "rumor", "text": "드나드는 손님에게 소문 듣기", "hint": "1시간 · 소문 %d/%d" % [RouteQueue.active_rumor_count(), RouteQueue.max_rumor_active()]})
	out.append_array(PassSystem.news_action())
	out.append({"id": "give_gift", "text": "동료에게 선물 건네기", "disabled": gs.companions.is_empty(),
		"hint": "동료가 없습니다" if gs.companions.is_empty() else "선물/특산물로 친밀도 상승 (동료당 일 1회)"})
	out.append({"id": "home_chat", "text": "동료와 안부 나누기", "disabled": gs.companions.is_empty() or HomesteadLife.chat_open_count() == 0,
		"hint": "동료가 없습니다" if gs.companions.is_empty() else ("오늘은 모두와 나눴습니다" if HomesteadLife.chat_open_count() == 0 else "하루 한 번 · 동료 %d명 · 친밀도 +2" % HomesteadLife.chat_open_count())})
	out.append({"id": "barracks", "text": "별채 막사(동료 보관·동행 편성)", "hint": "%d/%d" % [gs.barracks.size(), CompanionSystem.barracks_slots()]})
	out.append({"id": "outpost", "text": "파견소(동료를 보내 엽전·재료 벌기)", "hint": OutpostSystem.menu_hint()})
	out.append({"id": "stash", "text": "보관함(무게 제한 없음)", "hint": "%d/%d종 보관 · 음식은 날이 지나면 상함" % [gs.stash.size(), OutpostSystem.stash_capacity()]})
	if HomesteadDepot.available():
		var arr := HomesteadDepot.arrived().size()
		out.append({"id": "depot", "text": "택배 창고(이전 회차 장비)", "hint": ("도착한 택배 %d건" % arr) if arr > 0 else "남은 장비 %d종 · 주문 %d/%d건" % [HomesteadDepot.depot().size(), HomesteadDepot.parcels().size(), HomesteadDepot.MAX_PENDING]})
	out.append({"id": "showcase", "text": "진열실(답사록 전시)", "hint": "%d/%d권 · 3권마다 명성" % [gs.showcase.size(), OutpostSystem.showcase_slots()]})
	if st >= 2:
		out.append({"id": "sell", "text": "물건 팔기(거점 장터 거래)", "hint": "건물 2단계 편의"})
		out.append({"id": "upgrade", "text": "장비 강화(거점 화로)", "hint": "현재 최대 +%d강 · 건물이 커지면 더 높이" % CraftingSystem.max_upgrade_here()})
		var jq := _used_today("drill_joint")
		var js := joint_stage()
		out.append({"id": "drill_joint", "text": "[%s] 동행 동료 합동 수련(거점 연무장)" % JOINT_NAMES[js], "disabled": jq or gs.party.is_empty(),
			"hint": "오늘 합동 수련 완료" if jq else ("동행 동료가 있어야 합니다" if gs.party.is_empty() else "%d냥 · 3시간 · 병법·사+%d · 동행 동료 친밀도+%d" % [joint_cost(js), JOINT_XP[js], JOINT_BOND[js]])})
	if st >= 3:
		out.append({"id": "market_buy", "text": "물건 사기(거점 장터 거래)", "hint": "건물 3단계 편의"})
		out.append(_curriculum_action(gs.current_region, "drill", "drill", "병영 병법·무예 수련(거점 병영)", "병법·사"))
		out.append(SpecialSystem.barracks_action())
	out.append({"id": "seasonal", "text": "세시풍속 참여 (%s)" % gs.solar_term(), "hint": SideSystems.seasonal_available()})
	if bool(gs.flags.get("ch6_completed", false)) or gs.ending_seen:  # 여정 마감은 거점 건물에서만(대도시 관아·주막에서는 하지 않는다)
		var re_err: String = NewGamePlusSystem.can_retire_here()
		out.append({"id": "retire_cycle", "text": "★ 여정 마감 · 다음 회차 계승", "disabled": re_err != "",
			"hint": "가보·점수 승계" if re_err == "" else re_err})


static func _actions_trade_craft(fac: String, gs, out: Array) -> void:
	match fac:
		"gaekju":
			out.append({"id": "barracks", "text": "객주 막사(동료 보관·일행 편성)", "hint": "%d/%d 슬롯" % [gs.barracks.size(), CompanionSystem.barracks_slots()]})
			out.append({"id": "outpost", "text": "거점 파견소", "hint": OutpostSystem.menu_hint()})
			out.append({"id": "trade", "text": "무역 의뢰", "hint": ""})
			out.append({"id": "caravan_rivals", "text": "상단 계약·소문 (송상·만상·내상)", "hint": "납품하면 돈과 명성"})
			var ct_g := TradeSystem.caravan_tiers()
			var nxt_g: int = gs.caravan_level + 1
			if nxt_g < ct_g.size():
				var ci_g: Dictionary = ct_g[nxt_g]
				out.append({"id": "caravan_upgrade", "text": "행단 확장 → %s (Lv.%d)" % [String(ci_g["name"]), nxt_g],
					"hint": "%d냥 · 적재+%d · 속도+%d%% · 일유지 %d냥" % [int(ci_g["cost"]), int(ci_g["carry"]), int(round(float(ci_g["speed"]) * 100.0)), int(ci_g["upkeep"])]})
			else:
				out.append({"id": "caravan_upgrade", "text": "행단 확장 (최대 Lv.%d)" % gs.caravan_level, "disabled": true, "hint": "최고 단계"})
			if String(DataDB.get_row(gs.current_node).get("type", "")) == "city":
				var owned_b: bool = gs.branches.has(gs.current_node)
				out.append({"id": "branch_setup", "text": "대도시 객주 지점 (%s)" % ("운영 중" if owned_b else "설립"), "disabled": owned_b,
					"hint": "일 배당 +%d냥" % TradeSystem.branch_dividend(gs.current_node) if owned_b else "%d냥 · 일 배당 +%d냥" % [int(DataDB.overview.get("branches", {}).get("setup_cost", 3500)), TradeSystem.branch_dividend(gs.current_node)]})
		"market", "market5":
			out.append({"id": "shop", "text": "물건 사기", "hint": "5일 주기 갱신"})
			out.append({"id": "sell", "text": "물건 팔기", "hint": "원산지에서 멀수록 비싸게"})
			out.append({"id": "trade", "text": "무역 의뢰", "hint": ""})
			out.append({"id": "quest_board", "text": "장터 의뢰 게시판 (추천·청부)", "hint": "%d건" % (RouteQueue.board_quests(gs.current_node, "market").size() + SideSystems.board_commissions_for("market").size())})
			if fac == "market" and String(DataDB.get_row(gs.current_node).get("type", "")) == "city":
				var perf_used2 := _used_today("city_perform")
				out.append({"id": "city_perform", "text": "장터 풍류 공연 (일 1회)", "disabled": perf_used2,
					"hint": "오늘 공연 완료" if perf_used2 else "2시간 · 피로+12 · 엽전·명성·예(藝)+32"})
			if fac == "market":
				var is_cap: bool = String(Balance.province_of_node(String(gs.current_node)).get("capital", "")) == String(gs.current_node)
				out.append({"id": "invest", "text": "%s 발전기금 투자" % ("감영(도 전역 혜택)" if is_cap else "도시(국지 혜택·선택 과제)"), "hint": TradeSystem.invest_hint(gs.current_node)})
		"forge", "forge_basic", "gongbang", "carpenter":
			out.append({"id": "craft", "text": "도면 선택 → 단조·제작", "hint": "비전서 필요"})
			if fac in ["forge", "forge_basic"]:
				out.append({"id": "upgrade", "text": "장비 강화·재제작(+1~+5)", "hint": "현재 최대 +%d강" % CraftingSystem.max_upgrade_here()})
			var shop_txt: Array = {"forge": ["무기·갑옷·쇠붙이 구매", "칼·창·갑옷과 쇠 재료"], "forge_basic": ["농기구·무기 구매", "기초 무기와 쇠 재료"],
				"gongbang": ["공예품·가죽·천 구매", "공예 장식·가죽·천 재료"], "carpenter": ["목재·목제품 구매", "나무 재료와 목제 물건"]}.get(fac, ["구매", ""])
			out.append({"id": "shop", "text": shop_txt[0], "hint": shop_txt[1]})
		"bookstore":
			var bcap := cap_rank("bookstore_max_rank", 5)
			for k in GameState.KNOWLEDGE_KEYS:
				var r := int(gs.knowledge.get(k, 0))
				var used := _used_today("book:" + k)
				var h := "오늘 정독 완료" if used else ("서점 입문 상한(%d랭크) 도달" % bcap if r >= bcap else "%d냥 · 현재 %d/%d랭크 · 소문 +1" % [read_price(k), r, bcap])
				out.append({"id": "read:" + k, "text": "%s 강독서 정독" % DataDB.classes_doc.get("knowledge", {}).get("names", {}).get(k, k),
					"hint": h, "disabled": used or r >= bcap})
			out.append({"id": "shop", "text": "서책·비전서 구매", "hint": ""})
			out.append({"id": "takbon", "text": "판목 탁본 인출", "hint": SideSystems.takbon_can()})
		"yakbang", "hyeminseo", "yakryeongsi", "restaurant":
			out.append({"id": "shop", "text": "구매", "hint": ""})
			if fac == "restaurant":
				out.append({"id": "craft", "text": "조리", "hint": "조리서 필요"})
			else:
				out.append({"id": "craft", "text": "조제", "hint": "의서 필요"})
			if fac == "hyeminseo":
				out.append({"id": "cure_all", "text": "혜민서 진료(역병 무료 치료)", "hint": ""})


static func _actions_study_field(fac: String, gs, out: Array) -> void:
	match fac:
		"antique", "black_market", "hyanggyo":
			out.append({"id": "heritage_pending", "text": "유물 봉납" if fac == "hyanggyo" else "유물 매각", "hint": "가진 유물 %d점" % HeritageSystem.pending().size()})
			if fac != "hyanggyo":  # 향교는 유물 봉납과 강독만 — 물건은 장터·골동상에서 판다
				out.append({"id": "sell", "text": "물건 팔기", "hint": ""})
			if fac == "hyanggyo":
				out.append(_curriculum_action(gs.current_region, "hyanggyo", "hyanggyo_study", "경전·사서 강독", "유·사"))
		"yeokcham":
			out.append({"id": "swap_horse", "text": "마필 교체(탈것 기력 회복)", "hint": "%d냥" % swap_horse_cost()})
			out.append({"id": "fast_travel", "text": "역참 쾌속 이동", "hint": "경유 이벤트 생략"})
			out.append_array(MountainSystem.menu_action())
			out.append({"id": "shop", "text": "탈것 매매", "hint": ""})
			var ct_y := TradeSystem.caravan_tiers()
			var nxt_y: int = gs.caravan_level + 1
			if nxt_y < ct_y.size():
				var ci_y: Dictionary = ct_y[nxt_y]
				out.append({"id": "caravan_upgrade", "text": "행단 확장 → %s (Lv.%d)" % [String(ci_y["name"]), nxt_y],
					"hint": "%d냥 · 적재+%d · 속도+%d%%" % [int(ci_y["cost"]), int(ci_y["carry"]), int(round(float(ci_y["speed"]) * 100.0))]})
		"temple":
			var p_used := _used_today("temple_pray")
			var w_used := _used_today("temple_haewon")
			out.append({"id": "craft", "text": "염주·부적 만들기", "hint": "비전서 필요"})
			out.append({"id": "temple_rest", "text": "요사채 휴식(피로 60~80 회복)", "hint": ""})
			out.append_array(MountainSystem.menu_action())
			out.append(_curriculum_action(gs.current_region, "temple", "temple_study", "사찰 법문·경전 수련", "불"))
			var reg_has_shrine := false
			for nd0 in DataDB.nodes_in(gs.current_region):
				var facs0: Array = nd0.get("facilities", [])
				if ("bath" in facs0) or ("shrine" in facs0) or ("scenic" in facs0):
					reg_has_shrine = true
					break
			if not reg_has_shrine:
				out.append(_curriculum_action(gs.current_region, "shrine", "shrine_meditate", "명산 선도 명상·조식 수양", "선"))
			out.append({"id": "blessing", "text": "불가 헌납(7일 가호 · 일 1회)", "disabled": p_used,
				"hint": "오늘 기원 완료" if p_used else "%d냥 · 불+30" % int(DataDB.overview.get("facilities", {}).get("temple_blessing", {}).get("donation", 100))})
			out.append({"id": "haewon", "text": "원혼 해원(범종 타종 · 일 1회)", "disabled": w_used,
				"hint": "오늘 해원 완료" if w_used else "불교 지식 상승 (상한 %d랭크)" % cap_rank("facility_max_rank", 7)})
			out.append({"id": "shop", "text": "사찰 비록 구매", "hint": ""})
		"bath", "shrine":
			if fac == "bath":
				out.append({"id": "bath", "text": "온천욕(피로 완치·질병 치료·3일 버프)", "hint": ""})
			out.append(_curriculum_action(gs.current_region, "shrine", "shrine_meditate", "선도 명상·조식 수양", "선"))
		"checkpoint":
			out.append({"id": "checkpoint_info", "text": "검문 조건 확인", "hint": TravelSystem.checkpoint_block(gs.current_node) if TravelSystem.checkpoint_block(gs.current_node) != "" else "통과 가능"})
		"drill":
			out.append(_curriculum_action(gs.current_region, "drill", "drill", "병영 병법·무예 수련", "병법·사"))
			out.append(SpecialSystem.barracks_action())
			var js := joint_stage()
			var jq := _used_today("drill_joint")
			out.append({"id": "drill_joint", "text": "[%s] 동행 동료 합동 수련" % JOINT_NAMES[js], "disabled": jq or gs.party.is_empty(),
				"hint": "오늘 합동 수련 완료" if jq else ("동행 동료가 있어야 합니다" if gs.party.is_empty() else "%d냥 · 3시간 · 병법·사+%d · 동행 동료 친밀도+%d" % [joint_cost(js), JOINT_XP[js], JOINT_BOND[js]])})
			out.append({"id": "barracks", "text": "병영 막사(일행 편성·파견 보고)", "hint": "%d/%d 슬롯" % [gs.barracks.size(), CompanionSystem.barracks_slots()]})
			out.append({"id": "outpost", "text": "거점 파견소(편지로 의뢰)", "hint": OutpostSystem.menu_hint()})
		"bounty":
			out.append({"id": "bounty_board", "text": "토벌 현상수배", "hint": "%d건" % gs.bounties.size()})
		"beacon":
			out.append({"id": "takbon", "text": "판목 탁본 인출", "hint": SideSystems.takbon_can()})
		"scenic":
			out.append({"id": "hwacheop", "text": "화첩 기록(진경)", "hint": "%d건 가능" % SideSystems.hwacheop_available().size()})
			var has_bath := false
			for nd in DataDB.nodes_in(gs.current_region):
				var facs: Array = nd.get("facilities", [])
				if ("bath" in facs) or ("shrine" in facs):
					has_bath = true
					break
			if not has_bath:
				out.append(_curriculum_action(gs.current_region, "shrine", "shrine_meditate", "명산 선도 명상", "선"))
		"investigate":
			if _heritage_known_here():
				out.append({"id": "investigate", "text": "유적 정밀 조사", "hint": ""})
			out.append_array(MountainSystem.menu_action())
		"ferry":
			out.append({"id": "ferry", "text": "뱃길 선택", "hint": "풍향·요금"})
			if SeaSystem.is_port(gs.current_node):
				out.append({"id": "shop", "text": "배 사기", "hint": "사면 이 나루에 매어 둠"})
		"hazard":
			out.append({"id": "hazard_fight", "text": "고개 돌파(조우)", "hint": "위험"})


# ------------------------------------------------------------ 시설 서비스
static func _used_today(key: String) -> bool:
	return int(GameState.daily_limits.get(key, -1)) == GameState.day()


static func _mark_today(key: String) -> void:
	GameState.daily_limits[key] = GameState.day()


static func cap_rank(key: String, fallback: int) -> int:
	return int(DataDB.overview.get("facilities", {}).get("knowledge_caps", {}).get(key, fallback))


static func read_price(k: String) -> int:
	return int(round(Balance.curve(DataDB.overview.get("facilities", {}).get("bookstore", {}).get("knowledge_book_price", {}), maxi(1, int(GameState.knowledge.get(k, 0))))))


static func read_book(k: String) -> String:
	var gs := GameState
	if _used_today("book:" + k):
		return "오늘은 이미 해당 서책을 정독했습니다(내일 다시 가능)."
	var cap := cap_rank("bookstore_max_rank", 5)
	if int(gs.knowledge.get(k, 0)) >= cap:
		return "서점 입문서로는 %d랭크까지만 익힐 수 있습니다(향교·사찰·현장 탐방 필요)." % cap
	if not gs.spend_money(read_price(k)):
		return "엽전 부족"
	gs.add_knowledge_xp(k, int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("bookstore_read", 120)), cap)
	_mark_today("book:" + k)
	gs.advance_minutes(240)
	HiddenSystem.rumor_from_book(k)
	return ""


static func lesson_tier_done(reg: String, track: String) -> int:
	return int(GameState.completed_lessons.get("%s:%s" % [reg, track], 0))


static func track_completed_count(track: String) -> int:
	var total := 0
	for k in GameState.completed_lessons.keys():
		if String(k).ends_with(":" + track):
			total += int(GameState.completed_lessons[k])
	return total


static func _curriculum_entry(reg: String, track: String, tier: int) -> Dictionary:
	var arr: Array = DataDB.classes_doc.get("curriculum", {}).get(reg, {}).get(track, [])
	for l in arr:
		if int(l.get("tier", 0)) == tier:
			return l
	return {}


static func _curriculum_cost(entry: Dictionary, next_lv: int, fallback_cost: int) -> int:
	var cost := int(entry.get("cost", fallback_cost))
	if next_lv >= 2:
		var tot := 0
		for v in GameState.completed_lessons.values():
			tot += int(v)
		if tot >= 6:
			var mult := float(DataDB.overview.get("facilities", {}).get("deep_lesson_cost_mult", 1.6))
			cost = int(round(float(cost) * mult))
	return cost


static func _curriculum_action(reg: String, track: String, aid: String, fallback_name: String, stat_lbl: String) -> Dictionary:
	var done_lv := lesson_tier_done(reg, track)
	if done_lv >= 2:
		return {"id": aid, "text": "%s (이 권역 수료 완료)" % fallback_name, "disabled": true,
			"hint": "기초·심화 수료 완료 — 다른 권역에서 새로운 강론을 배울 수 있습니다."}
	var next_lv := done_lv + 1
	var entry := _curriculum_entry(reg, track, next_lv)
	var title := String(entry.get("title", fallback_name))
	var cost := _curriculum_cost(entry, next_lv, 30 if next_lv == 1 else 75)
	var hrs := int(entry.get("hours", 2 if next_lv == 1 else 4))
	var xp := int(entry.get("xp", 65 if next_lv == 1 else 95))
	var used := _used_today(aid)
	var lv_ko := "기초" if next_lv == 1 else "심화"
	return {"id": aid, "text": "[%s] %s" % [lv_ko, title], "disabled": used,
		"hint": "오늘 강론 완료" if used else "%d냥 · %d시간 · %s+%d (상한 %d랭크)" % [cost, hrs, stat_lbl, xp, cap_rank("facility_max_rank", 7)]}


static func _take_curriculum_lesson(track: String, aid: String, fallback_cost: int, fallback_hours: int, fallback_xp: int) -> String:
	var gs := GameState
	var reg := gs.current_region
	var done_lv := lesson_tier_done(reg, track)
	if done_lv >= 2:
		return "이 권역(%s)의 기초·심화 강론을 모두 수료했습니다. 다른 권역을 방문하세요." % String(DataDB.region_row(reg).get("name", reg))
	if _used_today(aid):
		return "오늘은 이미 해당 수련을 마쳤습니다."
	var next_lv := done_lv + 1
	var entry := _curriculum_entry(reg, track, next_lv)
	var cost := _curriculum_cost(entry, next_lv, fallback_cost)
	var hrs := int(entry.get("hours", fallback_hours))
	var xp := int(entry.get("xp", fallback_xp))
	var sub_xp := int(entry.get("sub_xp", 0))
	if not gs.spend_money(cost):
		return "비용(%d냥) 부족" % cost
	var cap := cap_rank("facility_max_rank", 7)
	var xkey := String(entry.get("xp_key", "yu"))
	if xkey == "class_aff":
		var aff := String(DataDB.class_row(gs.class_id).get("affinity", "yu"))
		xkey = aff if aff != "none" else "sa"
	gs.add_knowledge_xp(xkey, xp, cap)
	var skey := String(entry.get("sub_xp_key", ""))
	if skey != "" and sub_xp > 0:
		gs.add_knowledge_xp(skey, sub_xp, cap)
	var fat := float(entry.get("fatigue", 0.0))
	if fat != 0.0:
		gs.fatigue = clampf(gs.fatigue + fat, 0.0, 100.0)
	if track == "drill":
		gs.apply_food_buff({"atk_pct": 0.08, "def_pct": 0.05, "duration_battles": 3})
	_mark_today(aid)
	gs.advance_minutes(hrs * 60)
	gs.completed_lessons["%s:%s" % [reg, track]] = next_lv
	var lv_ko := "기초" if next_lv == 1 else "심화"
	var title := String(entry.get("title", track))
	var summary := String(entry.get("summary", ""))
	gs.note("【%s %s 수료】 「%s」 — %s" % [String(DataDB.region_row(reg).get("name", reg)), lv_ko, title, summary])
	var cnt := track_completed_count(track)
	if cnt >= 2:
		gs.learn_passive("pas_eq_%s_2" % track)
	if cnt >= 6:
		gs.learn_passive("pas_eq_%s_6" % track)
	return ""


static func hyanggyo_study() -> String:
	return _take_curriculum_lesson("hyanggyo", "hyanggyo_study", 30, 2, 65)


static func temple_study() -> String:
	return _take_curriculum_lesson("temple", "temple_study", 30, 2, 65)


static func shrine_meditate() -> String:
	return _take_curriculum_lesson("shrine", "shrine_meditate", 30, 2, 65)


static func city_perform_done(ok: bool) -> String:
	var gs := GameState
	if _used_today("city_perform"):
		return "오늘 도시 풍류 공연은 이미 마쳤습니다."
	var cfg: Dictionary = DataDB.overview.get("facilities", {}).get("city_perform", {})
	gs.fatigue = minf(100.0, gs.fatigue + float(cfg.get("fatigue", 12)))
	_mark_today("city_perform")
	gs.advance_minutes(int(cfg.get("hours", 2)) * 60)
	if not ok:
		gs.note("【도시 공연】 가락이 어긋나 관객들의 큰 박수는 얻지 못했습니다.")
		gs.stats_changed.emit()
		return ""
	var ye_rank := int(gs.party_knowledge().get("ye", 0))
	var art_cnt := 0
	for lsid in gs.learned_skills:
		var sk := DataDB.skill(String(lsid))
		if sk.has("art_kind") or String(lsid).begins_with("sk_art_"):
			art_cnt += 1
	var mon := 45 + gs.rank * 25 + ye_rank * 12 + art_cnt * 10
	var rep_raw := 25 + gs.rank * 12 + ye_rank * 6 + art_cnt * 8
	if gs.has_life_passive("pas_ye"):
		mon = int(round(float(mon) * 1.25))
		rep_raw = int(round(float(rep_raw) * 1.25))
	mon = mini(360, mon)
	gs.add_money(mon)
	var rep := gs.add_reputation(rep_raw, gs.current_region, true)
	gs.add_knowledge_xp("ye", int(cfg.get("ye_xp", 32)), cap_rank("facility_max_rank", 7))
	for cid in gs.party:
		CompanionSystem.add_bond(String(cid), 3, "도시 공연")
	gs.note("【도시 풍류 공연 성공】 엽전 +%d냥 · 명성 +%d (예술 기예 %d종 반영)" % [mon, rep, art_cnt])
	gs.stats_changed.emit()
	return ""


static func drill_cost() -> int:
	return int(round(Balance.curve(DataDB.overview.get("facilities", {}).get("drill", {}).get("cost", {}), GameState.rank)))


const JOINT_NAMES := ["기초", "숙련", "정예"]
const JOINT_XP := [40, 60, 85]
const JOINT_BOND := [2, 3, 4]
const JOINT_MULT := [0.5, 1.0, 1.8]


## 합동 수련 단계: 지금까지 한 횟수로 기초(0~2회) → 숙련(3~7회) → 정예(8회~)
static func joint_stage() -> int:
	var n := int(GameState.counters.get("drill_joint", 0))
	return 0 if n < 3 else (1 if n < 8 else 2)


static func joint_cost(stage: int) -> int:
	return int(round(float(drill_cost()) * JOINT_MULT[stage]))


## 병영에서 주인공과 동행 중인 동료만 함께 수련한다
static func drill_joint() -> String:
	var gs := GameState
	if gs.party.is_empty():
		return "동행 중인 동료가 있어야 합니다"
	if _used_today("drill_joint"):
		return "오늘은 이미 합동 수련을 마쳤습니다."
	var st := joint_stage()
	var cost := joint_cost(st)
	if not gs.spend_money(cost):
		return "비용(%d냥) 부족" % cost
	gs.add_knowledge_xp("sa", JOINT_XP[st], cap_rank("facility_max_rank", 7))
	gs.fatigue = clampf(gs.fatigue + 10.0, 0.0, 100.0)
	for cid in gs.party:
		CompanionSystem.add_bond(String(cid), JOINT_BOND[st], "병영 합동 수련")
	gs.apply_food_buff({"atk_pct": 0.08, "def_pct": 0.05, "duration_battles": 3})
	gs.counters["drill_joint"] = int(gs.counters.get("drill_joint", 0)) + 1
	_mark_today("drill_joint")
	gs.advance_minutes(180)
	gs.note("【병영 합동 수련 · %s】 동행 동료 %d명과 땀을 흘렸습니다 (-%d냥)" % [JOINT_NAMES[st], gs.party.size(), cost])
	gs.stats_changed.emit()
	return ""


static func drill() -> String:
	return _take_curriculum_lesson("drill", "drill", 30, 2, 65)


static func swap_horse_cost() -> int:
	var m := String(GameState.equipped.get("mount", ""))
	return 5 * int(DataDB.get_row(m).get("tier", 1)) if m != "" else 0


static func swap_horse() -> String:
	var gs := GameState
	if String(gs.equipped.get("mount", "")) == "":
		return "탈것이 없습니다"
	if not gs.spend_money(swap_horse_cost()):
		return "엽전 부족"
	gs.mount_stamina = 100.0
	gs.note("역참에서 마필을 교체했습니다(기력 100).")
	gs.stats_changed.emit()
	return ""


static func blessing() -> String:
	var gs := GameState
	if _used_today("temple_pray"):
		return "오늘 불가 헌납·기원은 이미 마쳤습니다."
	var b: Dictionary = DataDB.overview.get("facilities", {}).get("temple_blessing", {})
	if not gs.spend_money(int(b.get("donation", 100))):
		return "헌납금 부족"
	_mark_today("temple_pray")
	gs.add_field_status(String(b.get("buff", "BUFF_TEMPLE_GAHO")), float(b.get("days", 7)))
	gs.add_knowledge_xp("bul", 30, cap_rank("facility_max_rank", 7))
	return ""


static func haewon_done(ok: bool) -> void:
	var gs := GameState
	_mark_today("temple_haewon")
	if ok:
		gs.add_knowledge_xp("bul", 60, cap_rank("facility_max_rank", 7))
		gs.add_reputation(Balance.quest_reward(maxi(1, gs.rank - 1), "gwana_doc", "rep"), gs.current_region, true)
		gs.note("원혼이 성불했습니다.")
	else:
		gs.note("종소리가 흐트러졌습니다…")
	gs.advance_minutes(120)


## 조정 공문: 같은 권역 다른 대도시/역참으로 전달 (1~2등급 규칙: 동일 권역 2노드)
static func gwana_doc_quest() -> Dictionary:
	var gs := GameState
	var cands := DataDB.nodes_in(gs.current_region).filter(func(n): return n["id"] != gs.current_node and String(n["type"]) in ["city", "station", "fort"] and not n.get("hidden", false))
	if cands.is_empty():
		return {}
	var dst: Dictionary = cands[gs.rng.randi_range(0, cands.size() - 1)]
	return {"id": "q_doc_%d_%s" % [gs.day(), gs.current_node], "name": "공문 전달 → %s" % dst["name"], "tier": mini(gs.rank, 2),
		"type": "gwana_doc", "route": [gs.current_node, dst["id"]], "reward": {}}
