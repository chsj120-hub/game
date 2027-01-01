class_name CityScenes
extends RefCounted
## 고을 그림 위 단추 자리표(1920×1080 그림 기준, 단추 왼쪽 위 모서리). 보이는 높이는 위에서 848 까지다.
##  · 큰 고을은 구역을 여러 개 둔다. 구역을 옮겨도 시간은 흐르지 않는다.
##  · at: 시설 id · 명소 id(lm_…) · 유산 id(her_…) · "gate"(성 밖으로). 자리가 없는 것은 오른쪽 줄에 놓인다.
##  · npc: 사람이 설 자리(왼쪽 위 모서리, 지름 78) · hid: 아직 모르는 곳 "?" 자리
## 표가 없는 고을은 왼쪽(시설)·오른쪽(명소·이야기) 두 줄로 놓인다.

const SCENES := {
	"ND_17_TOWN_JOCHEON": [
		{"at": {"jumak": [190, 376], "forge_basic": [170, 262], "market5": [640, 262], "ferry": [1160, 372], "her_224": [1420, 420], "her_n014": [1190, 236],
			"homestead": [60, 520], "gate": [850, 700]},
			"npc": [[470, 560], [1400, 640], [680, 640]], "hid": [[1000, 352]]}],
	"ND_02_CITY_HANYANGGYEONGJO": [
		{"name": "숭례문 앞", "bg": "res://assets/scenes/district/hanyang_gate.png",
			"at": {"jumak": [150, 390], "gaekju": [740, 440], "forge": [1240, 520], "black_market": [420, 610], "lm_hanyang_sungryemun": [1440, 385], "gate": [1530, 650]},
			"npc": [[560, 700], [960, 740], [1290, 770]], "hid": [[1090, 660]]},
		{"name": "운종가", "bg": "res://assets/scenes/district/hanyang_market.png",
			"at": {"lm_hanyang_yukuijeon": [130, 452], "antique": [500, 556], "market": [745, 640], "restaurant": [1000, 470], "gongbang": [1268, 478],
				"lm_hanyang_podocheong": [1570, 410], "lm_hanyang_wongaksa": [900, 372]},
			"npc": [[1120, 735], [1600, 745], [420, 740]], "hid": [[284, 250]]},
		{"name": "궁궐 앞",
			"at": {"lm_hanyang_palace": [200, 190], "lm_hanyang_gyujanggak": [700, 560], "gwana": [1600, 430], "hyanggyo": [1210, 520], "bookstore": [1130, 640]},
			"npc": [[1040, 740], [1500, 740], [560, 740]], "hid": [[960, 420]]},
		{"name": "종묘·동대문", "bg": "res://assets/scenes/district/hanyang_jongmyo.png",
			"at": {"lm_hanyang_jongmyo": [170, 440], "yakbang": [860, 455], "hyeminseo": [1290, 450], "lm_hanyang_heunginjimun": [1440, 320], "carpenter": [1620, 610]},
			"npc": [[1330, 760], [690, 760], [330, 760]], "hid": [[1040, 760]]}],
}


static func districts(nid: String) -> Array:
	return SCENES.get(nid, [])


## key(시설·명소·유산 id)가 있는 구역. 자리표에 없으면 첫 구역
static func district_of(nid: String, key: String) -> int:
	var ds := districts(nid)
	for i in ds.size():
		if ds[i]["at"].has(key):
			return i
	return 0
