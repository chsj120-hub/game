"""links.txt + khs.json 을 01_heritage(public_data·designation)와 24_story(지정 구분 문제)에, museum.txt + voice.json 을 35_museum.json 에 옮긴다. 여러 번 돌려도 결과가 같다.
S=같은 유산 → 공식 종목을 그대로 적는다. P=관련 지정유산, L=장소만 확인, 없음=지정 확인 안 됨 / 북한 지역 유산.
지정 구분 문제는 S 이면서 국보·보물·사적·명승일 때만 남기고 답을 공식 종목에 맞춘다. 줄바꿈(CRLF)과 나머지 글자는 건드리지 않는다."""
import os, re, json, collections
HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "..", "data")
K = json.load(open(os.path.join(HERE, "khs.json"), encoding="utf-8"))
L = {}
for l in open(os.path.join(HERE, "links.txt"), encoding="utf-8"):
    if l.strip() and l[0] != "#":
        a, r, c = l.split()
        L["her_" + a] = (r, c)
MUSEUM = {}
for l in open(os.path.join(HERE, "museum.txt"), encoding="utf-8"):
    if l.strip() and l[0] != "#":
        a, r, *v = l.strip().split("|")
        MUSEUM[a] = dict(zip(("name", "holder", "era", "material", "size"), v), rel={"S": "same", "N": "near", "K": "kind", "T": "tool", "A": "about"}[r],
                         url="https://www.emuseum.go.kr/detail?relicId=PS" + v[5] if v[5] else "")
PHOTOS = {}  # 옛 사진(국립중앙박물관 유리건판): 그림 파일은 photos.py 가 assets/codex/photos 에 만든다
for l in open(os.path.join(HERE, "photos.txt"), encoding="utf-8"):
    if l.strip() and l[0] != "#":
        a, num, name, _, e = l.strip().split("|")[:5]
        PHOTOS[a] = {"file": num, "name": name, "era": e}
REL = {"S": "same", "P": "related", "L": "place"}
NORTH_MAP = {"MAP_%d" % i for i in range(11, 17)}
NORTH_ID = {"her_" + x for x in "015 023 279 037 110 158 159 253 254 n249 n250 n252 n254".split()}  # 개성·금강산·회양·통천·고성 삼일포·평강
SIDO = {"서울특별시": "서울", "부산광역시": "부산", "대구광역시": "대구", "인천광역시": "인천", "대전광역시": "대전", "울산광역시": "울산", "경기도": "경기",
        "강원특별자치도": "강원", "강원도": "강원", "충청북도": "충북", "충청남도": "충남", "전북특별자치도": "전북", "전라북도": "전북", "경상북도": "경북",
        "경상남도": "경남", "제주특별자치도": "제주", "제주도": "제주", "전남광주통합특별시": "전남광주", "전남광주특별시": "전남광주", "세종특별자치시": "세종"}
ERA = [("선사 시대", "구석기|신석기|청동기|선사"), ("삼국 시대", "고구려|백제|가야|삼국|(?<!통일)(?<!통일 )신라"), ("통일신라 시대", "통일 ?신라"), ("고려 시대", "고려"), ("조선 시대", "조선")]

ERA_SKIP = ("강진 백련사 사적비", "익산 왕궁리 오층석탑 사리장엄구")  # 받침과 비, 탑과 사리구의 시대에 여러 설이 있다


def address(x):
    a = re.split(r"\s*(?:/|\(지번\))", x["address"])[0].strip(" ,/")
    return "" if a in ("", "기타") or "미상" in a else a


def place(a):
    t = a.split()
    if len(t) < 2 or not re.search(r"[시군구]$", t[1]):
        return ""
    return SIDO.get(t[0], t[0]) + " " + t[1]


def era(x):
    if x["kind"] not in ("국보", "보물") or x["name"] in ERA_SKIP:  # 사적·명승은 터를 잡은 때와 지금 모습의 때가 달라 묻지 않는다
        return ""
    hit = [n for n, p in ERA if re.search(p, x["age"])]
    return hit[0] if len(hit) == 1 else ""


def main():
    p1 = os.path.join(DATA, "01_heritage.json")
    raw = open(p1, encoding="utf-8", newline="").read()
    rows = json.loads(raw)["heritage"]
    kind = {}
    for h in rows:
        i = h["id"]
        at = raw.index('"id": "%s"' % i)
        m = re.compile(r'"public_data": \{.*?\r\n(\s*)\}', re.S).search(raw, at)
        ind = m.group(1)
        pd = {"provider": "", "license": "", "ccbaKdcd": "", "ccbaAsno": "", "ccbaCtcd": "", "source_url": "", "description": ""}
        des = h["designation"]
        if i in L:
            r, c = L[i]
            x = K[c]
            a = address(x)
            pd.update(provider="국가유산청", license="공공데이터포털 이용허락범위 제한 없음", ccbaKdcd=x["ccbaKdcd"], ccbaAsno=x["ccbaAsno"], ccbaCtcd=x["ccbaCtcd"],
                      source_url="https://www.heritage.go.kr/heri/cul/culSelectDetail.do?ccbaCpno=" + c, relation=REL[r], official_name=x["name"],
                      official_kind=x["kind"], address=a, place=place(a), era=era(x))
            des = x["kind"] if r == "S" else ("관련 지정유산(%s)" % x["kind"] if r == "P" else "지정 확인 안 됨")
            kind[i] = (r, x["kind"])
        elif des == "비지정(창작)":
            pass
        elif h["region"] in NORTH_MAP or i in NORTH_ID:
            des = "북한 지역 유산"
        else:
            des = "지정 확인 안 됨"
        body = ",".join("\r\n%s %s: %s" % (ind, json.dumps(k), json.dumps(v, ensure_ascii=False)) for k, v in pd.items())
        raw = raw[:m.start()] + '"public_data": {' + body + "\r\n" + ind + "}" + raw[m.end():]
        end = raw.find('"id": "her_', at + 10)
        end = len(raw) if end < 0 else end
        blk, n = re.subn(r'"designation": "[^"]*"', lambda _: '"designation": "%s"' % des, raw[at:end])
        assert n == 1, i
        raw = raw[:at] + blk + raw[end:]
    new = json.loads(raw)["heritage"]
    strip = lambda h: {k: v for k, v in h.items() if k not in ("public_data", "designation")}
    assert [strip(h) for h in new] == [strip(h) for h in rows]
    open(p1, "w", encoding="utf-8", newline="").write(raw)

    V = json.load(open(os.path.join(HERE, "voice.json"), encoding="utf-8"))  # 국가유산청 녹음 해설 주소: 같은 유산과 관련 지정유산만
    doc = {"_schema": {"note": "tools/heritage/apply_links.py 가 만든다. items=박물관 소장품(museum.txt), voice=국가유산청 녹음 해설 주소(voice.json), photos=국립중앙박물관 유리건판(photos.txt)"},
           "items": MUSEUM, "voice": {i: V[c] for i, (r, c) in L.items() if r in "SP" and c in V}, "photos": PHOTOS}
    open(os.path.join(DATA, "35_museum.json"), "w", encoding="utf-8", newline="\n").write(json.dumps(doc, ensure_ascii=False, indent=1) + "\n")

    p2 = os.path.join(DATA, "24_story.json")
    s = open(p2, encoding="utf-8", newline="").read()
    s = s.replace("무엇의 실마리인이?", "무엇의 실마리인가?")
    mv = s.index('"mg_variants"')
    pat = re.compile(r'(,\s*)?\{\s*"q": "[^"]*지정 구분\)?은\?",\s*"options": \[[^\]]*\],\s*"answer": \d+\s*\}(\s*,)?')
    cnt = collections.Counter()

    def fix(m):
        if m.start() < mv:
            return m.group(0)
        hid = re.findall(r'"(her_\w+)": \{', s[mv:m.start()])[-1]
        r, k = kind.get(hid, ("-", ""))
        t = m.group(0)
        if r == "S" and k in ("국보", "보물", "사적", "명승"):
            ops = json.loads(re.search(r'"options": (\[[^\]]*\])', t).group(1))
            if k in ops:
                n = re.sub(r'"answer": \d+', '"answer": %d' % ops.index(k), t)
                cnt["답 고침" if n != t else "그대로"] += 1
                return n
        cnt["뺌"] += 1
        return m.group(1) if m.group(1) and m.group(2) else ""
    s = pat.sub(fix, s)
    d = json.loads(s)
    for hid, v in d["mg_variants"].items():
        b = v.get("params", {}).get("bank")
        assert b is None or len(b) > v["params"].get("need", 3), hid
    open(p2, "w", encoding="utf-8", newline="").write(s)
    print("이어진 유산", len(kind), collections.Counter(r for r, _ in kind.values()), "고유 기록", len({c for _, c in L.values()}), "· 문제", dict(cnt))


main()