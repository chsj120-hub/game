#!/usr/bin/env python3
"""설치한 그림(assets/illust)을 data/24_story.json 의 이야기에 연결한다. 주문서: review_art_jobs.json

  python tools/art/review_art_link.py --check    바뀔 곳만 보기
  python tools/art/review_art_link.py            연결(다시 돌려도 결과가 같다)
대상: ill_bond_<동료> → quest:q_bond_<동료> 마무리의 첫 동료 대사,
      주문서에 "quest" 가 있는 것 → 그 의뢰의 마무리 첫 줄("at": "outro") 또는 가장 긴 장면의 첫 줄("at": "step").
이미 그림이 있는 이야기, 아직 설치하지 않은 그림은 건너뛴다. 24_story 는 CRLF 이므로 글 삽입으로만 고친다.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STORY = ROOT / "data" / "24_story.json"


def main():
    jobs = json.loads((ROOT / "tools/art/review_art_jobs.json").read_text(encoding="utf-8"))["jobs"]
    raw = STORY.read_bytes().decode("utf-8")
    nar = json.loads(raw.lstrip("\ufeff"))["narratives"]
    done = 0
    for jid, job in jobs.items():
        qid = job.get("quest") or ("q_bond_" + jid[9:] if jid.startswith("ill_bond_") else "")
        n = nar.get("quest:" + qid)
        if not n or not (ROOT / "assets/illust" / f"{jid}.png").exists() or '"ill_' in json.dumps(n):
            continue
        if job.get("at") == "step":
            scene = max(n["steps"], key=lambda s: len(s.get("lines", [])))
            line = scene["lines"][0]
        else:
            lines = n["outro"]["lines"]
            line = next((x for x in lines if str(x["who"]).startswith("cp_")), lines[0]) if jid.startswith("ill_bond_") else lines[0]
        # 이 이야기 구간 안에서 그 대사의 text 값 바로 뒤에 넣는다
        a = raw.index(f'"quest:{qid}": {{')
        m = re.search(r'\r?\n    "quest:', raw[a + 5:])
        b = a + 5 + m.start() if m else len(raw)
        key = '"text": ' + json.dumps(line["text"], ensure_ascii=False)
        part = raw[a:b]
        if part.count(key) != 1:
            print("건너뜀(자리를 하나로 정할 수 없음)", jid, part.count(key))
            continue
        at = a + part.index(key)
        pad = re.search(r'[ \t]*$', raw[:at]).group(0)
        nl = "\r\n" if "\r\n" in raw else "\n"
        add = {"needed": True, "illust_id": jid, "illust_prompt": job["prompt"].removeprefix("Scene: ")}
        body = json.dumps(add, ensure_ascii=False, indent=1).replace("\n", nl + pad)
        raw = raw[:at] + '"illust": ' + body + "," + nl + pad + raw[at:]
        done += 1
        print("연결", jid, "→", qid, job.get("at", "outro"))
    json.loads(raw.lstrip("\ufeff"))
    if "--check" not in sys.argv and done:
        STORY.write_bytes(raw.encode("utf-8"))
    print(f"{done}곳" + (" (확인만)" if "--check" in sys.argv else ""))


if __name__ == "__main__":
    main()
