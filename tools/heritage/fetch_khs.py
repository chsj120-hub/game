"""links.txt 의 번호로 국가유산청 상세 자료를 받아 khs.json 에 모은다(표시용 최소 항목만).
쓰는 법: python tools/heritage/fetch_khs.py <목록 json>   (목록: SearchKindOpenapiList 를 모은 것)"""
import sys, os, re, json, time, urllib.request, concurrent.futures as cf
HERE = os.path.dirname(os.path.abspath(__file__))
by = {k["ccbaCpno"]: k for k in json.load(open(sys.argv[1], encoding="utf-8"))}
links = [l.split() for l in open(os.path.join(HERE, "links.txt"), encoding="utf-8") if l.strip() and l[0] != "#"]
cp = sorted({l[2] for l in links})
miss = [c for c in cp if c not in by]
if miss:
    sys.exit("목록에 없는 번호: " + ", ".join(miss))


def get(c):
    k = by[c]
    u = "https://www.khs.go.kr/cha/SearchKindOpenapiDt.do?ccbaKdcd=%s&ccbaAsno=%s&ccbaCtcd=%s" % (k["ccbaKdcd"], k["ccbaAsno"], k["ccbaCtcd"])
    for _ in range(3):
        try:
            t = urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"}), timeout=20).read().decode("utf-8", "replace")
            f = lambda a: re.sub(r"\s+", " ", (re.search(r"<%s>\s*(?:<!\[CDATA\[)?(.*?)(?:\]\]>)?\s*</%s>" % (a, a), t, re.S) or [0, ""])[1]).strip()
            return c, {"name": f("ccbaMnm1"), "kind": f("ccmaName"), "address": f("ccbaLcad"), "age": f("ccceName"), "holder": f("ccbaAdmin"), "cancelled": f("ccbaCncl"),
                       "ccbaKdcd": k["ccbaKdcd"], "ccbaAsno": k["ccbaAsno"], "ccbaCtcd": k["ccbaCtcd"]}
        except Exception:
            time.sleep(1)
    return c, None


with cf.ThreadPoolExecutor(5) as e:
    out = dict(e.map(get, cp))
bad = [c for c, v in out.items() if not v or not v["name"] or v["cancelled"] == "Y"]
json.dump(out, open(os.path.join(HERE, "khs.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("연결", len(links), "· 고유 기록", len(cp), "· 문제", bad)