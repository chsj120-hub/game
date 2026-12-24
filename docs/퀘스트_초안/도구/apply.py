"""apply.py TAG... [--check] : docs/퀘스트_초안/<TAG>.json 에서 고친 이벤트를 data/20_events.json 의 같은 id 블록과 바꿔 넣는다.
merge.py 는 이미 있는 id 를 건너뛰므로, 기존 퀘스트를 다듬은 뒤에는 이 도구를 쓴다. CRLF 를 유지한다.
--check 는 바뀔 이벤트만 보여 주고 저장하지 않는다."""
import json, os, sys

sys.stdout.reconfigure(encoding="utf-8")
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
DATA = "data/20_events.json"
tags = [a for a in sys.argv[1:] if not a.startswith("--")]
text = open(DATA, encoding="utf-8", newline="").read()
dec = json.JSONDecoder()
changed = []
for tag in tags:
    for e in json.load(open(f"docs/퀘스트_초안/{tag}.json", encoding="utf-8-sig"))["events"]:
        mark = f'"id": "{e["id"]}"'
        if mark not in text:
            print("없는 id(새 퀘스트는 merge.py):", e["id"])
            continue
        start = text.rindex("{", 0, text.index(mark))
        old, end = dec.raw_decode(text, start)
        if old == e:
            continue
        body = json.dumps(e, ensure_ascii=False, indent=2).split("\n")
        text = text[:start] + "\r\n".join(("" if n == 0 else "    ") + ln for n, ln in enumerate(body)) + text[end:]
        changed.append(e["id"])
json.loads(text)
if "--check" not in sys.argv and changed:
    open(DATA, "w", encoding="utf-8", newline="").write(text)
print(("바뀔" if "--check" in sys.argv else "바꾼"), "이벤트", len(changed), changed)
