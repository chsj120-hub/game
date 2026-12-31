class_name RoadStrip
extends RefCounted
## 지형에 맞는 길 조각을 이어 붙여 반복한다. 그림: assets/parallax/road/<종류>_<1~6>.png
## 그림이 없으면 null 을 돌려주고 FieldView 가 지금 흙길을 그린다. 규격은 docs/길_그림_지침.md

const DIR := "res://assets/parallax/road/"
## 종류: highway 관도 · dirt 흙길 · grass 수풀길 · forest 숲길 · sea 해안길 · river 강변길 · basalt 현무암 돌길 · pass 고갯길 · wall 돌담길 · paddy 논둑길
const PASS_NODES := ["temple", "fort", "beacon", "stupa", "shrine"]
const PADDY_REGIONS := ["MAP_02", "MAP_05", "MAP_06", "MAP_07", "MAP_08", "MAP_11", "MAP_12"]
const JEJU := "MAP_17"
## 양끝에 단색 사각형이 남은 그림은 길이 이어진 부분만 쓴다 [시작, 끝] (그림 폭에 대한 비율)
const CLEAN_PART := {"basalt_1": [0.24, 0.83], "basalt_2": [0.24, 0.83], "basalt_3": [0.24, 0.83],
	"river_1": [0.235, 0.965], "river_2": [0.075, 0.935], "paddy_2": [0.24, 1.0], "pass_1": [0.106, 0.905], "pass_3": [0.17, 0.81]}

var _variants := {}  ## 종류 -> 그림 목록
var _segments := {}  ## 화면 조각 번호 -> 그림 (한 번 정하면 지나갈 때까지 유지)


## 지금 걷는 곳의 길 종류. water: "" · "sea" · "river"
static func kind_for(terrain: String, water: String, node_type: String, season: int, region: String = "") -> String:
	if water != "":
		return water
	if region == JEJU:
		return "basalt"
	if terrain == "mountain":
		return "pass" if node_type in PASS_NODES else "forest"
	if node_type == "city":
		return "highway"
	if node_type in ["town", "station"]:
		return "wall"
	if region in PADDY_REGIONS and (season == 1 or season == 2):
		return "paddy"
	return "grass" if season <= 1 else "dirt"


func variants(kind: String) -> Array:
	if not _variants.has(kind):
		var list := []
		for i in range(1, 7):
			var path := DIR + "%s_%d.png" % [kind, i]
			if ResourceLoader.exists(path):
				var image := load(path) as Texture2D
				if image == null:
					continue
				var part: Array = CLEAN_PART.get("%s_%d" % [kind, i], [])
				if not part.is_empty():
					var clean := AtlasTexture.new()
					clean.atlas = image
					clean.region = Rect2(image.get_width() * part[0], 0, image.get_width() * (part[1] - part[0]), image.get_height())
					list.append(clean)
				else:
					list.append(image)
		_variants[kind] = list
	return _variants[kind]


## index 번째 화면 조각. 새 조각은 오른쪽에서 들어올 때 그때의 지형으로 정한다
func segment(index: int, kind: String) -> Texture2D:
	if _segments.has(index):
		return _segments[index]
	var list := variants(kind)
	if list.is_empty():
		list = variants("dirt")
	if list.is_empty():
		return null
	var pick := int(absi(hash("%s:%d" % [kind, index])) % list.size())
	if list.size() > 1 and _segments.get(index - 1) == list[pick]:
		pick = (pick + 1) % list.size()
	for old in _segments.keys():
		if absi(int(old) - index) > 2:
			_segments.erase(old)
	_segments[index] = list[pick]
	return list[pick]
