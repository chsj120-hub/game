"""e뮤지엄 소장품 오픈API(공공데이터포털 15159017)를 부르는 작은 도구. 게임은 이 파일을 쓰지 않는다.
  인증키는 저장소 밖 ~/.koreanmap/emuseum_key.txt 에서 읽고, 화면·오류·저장 파일 어디에도 남기지 않는다. 하루 1,000번까지.
  python emuseum.py list name=빗창 museumCode=...    python emuseum.py detail id=PS01...    python emuseum.py code parentCode=..."""
import hashlib, json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
import xml.etree.ElementTree as ET

BASE = "https://apis.data.go.kr/1371027/openapi/"
HOME = os.path.join(os.path.expanduser("~"), ".koreanmap")
CACHE = os.path.join(HOME, "emuseum_cache")
calls = 0


def _tree(e):
    if len(e) == 0:
        return (e.text or "").strip()
    if e.tag == "data":  # <item key="name" value="빗창"/>
        return {c.get("key"): (c.get("value") or "").strip() for c in e}
    return [_tree(c) for c in e] if e.tag == "list" else {c.tag: _tree(c) for c in e}


def call(op, **q):
    """응답을 dict 로 돌려준다. 같은 물음은 저장해 둔 답을 쓴다."""
    global calls
    if op != "detail":
        q = {"numOfRows": 20, "pageNo": 1, **q}
    os.makedirs(CACHE, exist_ok=True)
    f = os.path.join(CACHE, hashlib.sha1((op + json.dumps(q, sort_keys=True, default=str)).encode()).hexdigest()[:20] + ".xml")
    if os.path.exists(f):
        return _tree(ET.parse(f).getroot())
    key = open(os.path.join(HOME, "emuseum_key.txt"), encoding="utf-8-sig").read().strip()
    hide = lambda s: re.sub(r"(?i)serviceKey=[^&\s]*", "serviceKey=***", s.replace(key, "***"))
    url = BASE + op + "?" + urllib.parse.urlencode({"serviceKey": key, **q})
    calls += 1
    time.sleep(0.15)
    try:
        raw = urllib.request.urlopen(url, timeout=20).read()
    except urllib.error.HTTPError as x:
        raise RuntimeError(hide("HTTP %d %s" % (x.code, x.read()[:300].decode("utf-8", "replace")))) from None
    except Exception as x:
        raise RuntimeError(hide(str(x))) from None
    try:
        out = _tree(ET.fromstring(raw))
    except ET.ParseError:
        raise RuntimeError(hide("XML 아님: " + raw[:300].decode("utf-8", "replace"))) from None
    if not isinstance(out, dict) or out.get("resultCode") not in ("00", "0", "0000"):
        raise RuntimeError(hide("오류 응답: " + json.dumps(out, ensure_ascii=False)[:300]))
    if key.encode() not in raw:
        open(f, "wb").write(raw)
    return out


if __name__ == "__main__":
    print(json.dumps(call(sys.argv[1], **dict(a.split("=", 1) for a in sys.argv[2:])), ensure_ascii=False, indent=1))
