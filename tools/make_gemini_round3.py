#!/usr/bin/env python3
"""제미나이 3차 요청 파일 만들기 — 주인공별(상인·어사·도사) 대사 · 선택 직후 반응 · 보상별 마무리.
  A 묶음: 가치관 선택지가 붙은 퀘스트 119건(선택지 뼈대는 이미 data 에 합쳐짐) → 반응·마무리·보상 줄 쓰기
  B 묶음: 주인공 대사 중 hero_variants 가 없는 줄 전부(퀘스트·이벤트·노상 이벤트) → 3인 변주 쓰기
출력: docs/choice_round3/  (A_batch_NN.json, B_batch_NN.json, lookup_*.csv 사본)
  python tools/make_gemini_round3.py
"""
import csv
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "choice_round3"
OUT.mkdir(parents=True, exist_ok=True)
R2 = ROOT / "docs" / "choice_round2"


def load(p):
    return json.loads((ROOT / p).read_text(encoding="utf-8"))


def names(csvname):
    d = {}
    with (R2 / csvname).open(encoding="utf-8-sig") as fh:
        for r in csv.DictReader(fh):
            d[r["id"]] = r["이름"]
    return d


ITEM, COMP, NODE = names("lookup_items.csv"), names("lookup_companions.csv"), names("lookup_nodes.csv")
S = load("data/24_story.json")
QUESTS = {q["id"]: q for q in S["quests"]}


def disp(who):
    base = who.split("@")[0]
    if base == "hero":
        return "주인공"
    if base.startswith("npc:"):
        return base.split(":")[-1]
    return COMP.get(base, base)


def lines_text(lines):
    return [{"who": l["who"].split("@")[0], "name": disp(l["who"]), "text": l["text"]} for l in lines]


def reward_info(q):
    r = q.get("reward", {})
    out = []
    if "item" in r:
        out.append({"kind": "item", "name": ITEM.get(r["item"], r["item"])})
    if "money" in r:
        out.append({"kind": "money"})
    for k, v in r.get("knowledge_xp", {}).items():
        out.append({"kind": "knowledge", "key": k})
    if "heritage_unlock" in r:
        out.append({"kind": "heritage_unlock", "id": r["heritage_unlock"]})
    if "learn_skill" in r:
        out.append({"kind": "skill", "id": r["learn_skill"]})
    if "reveal_hidden_region" in r or "reveal_hidden_node" in r:
        out.append({"kind": "reveal_hidden_place"})
    if "title" in r:
        out.append({"kind": "title"})
    return out


# ---------------------------------------------------------------- A
def build_a():
    items = []
    for qid, q in QUESTS.items():
        nn = S["narratives"].get("quest:" + qid)
        if not nn:
            continue
        where = None
        for i, st in enumerate(nn["steps"]):
            if st.get("choices") and all("value" in c for c in st["choices"]):
                where = {"step": i}
        if where is None and nn.get("outro", {}).get("choices") and all("value" in c for c in nn["outro"]["choices"]):
            where = {"outro": True}
        if where is None:
            continue
        sc = nn["steps"][where["step"]] if "step" in where else nn["outro"]
        cast, seen = [], set()
        for part in [nn["intro"]] + nn["steps"] + [nn["outro"]]:
            for l in part.get("lines", []):
                w = l["who"].split("@")[0]
                if w != "hero" and w not in seen:
                    seen.add(w)
                    cast.append({"who": w, "name": disp(w)})
        items.append({
            "quest": qid, "name": nn.get("title", q["name"]), "tier": q["tier"], "type": q["type"],
            "route": [{"id": n, "name": NODE.get(n, n)} for n in q["route"]],
            "reward": reward_info(q),
            "cast": cast,
            "attach": where,
            "narrative": {"intro": lines_text(nn["intro"]["lines"]),
                          "steps": [lines_text(s["lines"]) for s in nn["steps"]],
                          "outro": lines_text(nn["outro"]["lines"])},
            "choices": [{"id": c["id"], "text": c["text"], "value": c["value"], "note": c["effects"].get("note", ""),
                         "effects_summary": {k: v for k, v in c["effects"].items() if k not in ("note", "flag", "value")},
                         "flag": c["effects"]["flag"]} for c in sc["choices"]],
        })
    items.sort(key=lambda x: (-x["tier"], x["quest"]))
    return items


# ---------------------------------------------------------------- B
def collect_b():
    found = []

    def walk(o, path, title):
        if isinstance(o, dict):
            t = title
            for k in ("title", "name"):
                if isinstance(o.get(k), str) and o[k]:
                    t = o[k]
                    break
            for k, v in o.items():
                walk(v, path + [k], t)
        elif isinstance(o, list):
            is_lines = o and all(isinstance(x, dict) and "who" in x and "text" in x for x in o)
            for i, v in enumerate(o):
                if is_lines and v.get("who", "").split("@")[0] == "hero" and "hero_variants" not in v:
                    found.append({"path": path + [i], "title": title,
                                  "prev": lines_text(o[max(0, i - 2):i]), "next": lines_text(o[i + 1:i + 2]),
                                  "text": v["text"], "emotion": v.get("emotion", "")})
                walk(v, path + [i], title)
    for f in ("24_story.json", "20_events.json", "27_road_events.json"):
        walk(load("data/" + f), [f], "")
    return found


def main():
    for p in OUT.glob("*.json"):
        p.unlink()
    a = build_a()
    for i in range(0, len(a), 12):
        (OUT / f"A_batch_{i // 12 + 1:02d}.json").write_text(json.dumps(a[i:i + 12], ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    b = collect_b()
    rows = []
    for x in b:
        f = x["path"][0]
        addr = f.replace(".json", "") + ":" + "/".join(str(p) for p in x["path"][1:])
        rows.append({"addr": addr, "scene": x["title"], "prev": x["prev"], "line": x["text"], "emotion": x["emotion"], "next": x["next"]})
    # 같은 장면의 줄이 한 묶음에 모이도록 주소 순 유지, 100줄씩
    n = 0
    for i in range(0, len(rows), 100):
        n += 1
        (OUT / f"B_batch_{n:02d}.json").write_text(json.dumps(rows[i:i + 100], ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    for f in ("lookup_nodes.csv", "lookup_items.csv", "lookup_companions.csv"):
        shutil.copy(R2 / f, OUT / f)
    (OUT / ".gdignore").write_text("", encoding="utf-8")
    print("A", len(a), "건 /", (len(a) + 11) // 12, "묶음 · B", len(rows), "줄 /", n, "묶음")


if __name__ == "__main__":
    main()
