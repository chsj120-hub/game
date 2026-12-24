"""merge.py TAG... : agy raw answer -> draft json -> auto fix/check -> 20_events.json + lore_gate"""
import json, re, os, sys
sys.stdout.reconfigure(encoding="utf-8")
os.chdir(r"C:\Users\USER\Desktop\koreanmap\game")
D = "docs/퀘스트_초안"


def load(p):
    return json.load(open(p, encoding="utf-8-sig"))


def rows(fn):
    for v in load(fn).values():
        if isinstance(v, list) and v and isinstance(v[0], dict) and "id" in v[0]:
            return {x["id"]: x for x in v}
    return {}


nodes = {n["id"]: n for n in load("data/regions.json")["nodes"]}
enemies = rows("data/12_enemies.json")
mgs = {m["id"] for m in load("data/21_minigames.json")["minigames"]}
items = set()
for f in os.listdir("data"):
    if f.endswith(".json") and f[:2] in ("02", "03", "04", "05", "06", "08", "09", "10", "11", "15", "16"):
        items |= set(rows("data/" + f))
her = {r["id"]: r for r in load("data/01_heritage.json")["heritage"]}
# 퀘스트 길목·해금 대상이라 이야기가 있어도 잠그지 않는 유산
NO_GATE = {"her_024", "her_130", "her_hwanghae_01"}
EMO = {"angry", "determined", "humorous", "neutral", "sad", "serious", "surprised", "warm"}
EMO_MAP = {"calm": "serious", "tired": "sad", "happy": "warm", "joy": "warm", "proud": "determined", "worried": "serious",
           "curious": "neutral", "excited": "surprised", "solemn": "serious", "fear": "surprised", "gentle": "warm"}


def fix(o, ctx):
    if isinstance(o, dict):
        if "emotion" in o and o["emotion"] not in EMO:
            o["emotion"] = EMO_MAP.get(o["emotion"], "neutral")
        for k, v in o.items():
            fix(v, ctx)
    elif isinstance(o, list):
        for x in o:
            fix(x, ctx)


def check(e, region):
    bad = []
    hid = e["id"][len("ev_"):]
    if hid not in her:
        return ["unknown heritage " + e["id"]]
    for i, s in enumerate(e["stages"]):
        n = s.get("node")
        if n not in nodes or nodes[n]["region"] != region:
            bad.append(f"s{i} node {n}")
        a = s.get("action")
        if a == "battle":
            for w in s.get("waves", []):
                bad += [f"s{i} enemy {x}" for x in w if x not in enemies]
            if not s.get("waves"):
                bad.append(f"s{i} no waves")
        elif a == "minigame" and s.get("minigame") not in mgs:
            bad.append(f"s{i} mg {s.get('minigame')}")
        elif a == "deliver" and s.get("item") not in items:
            bad.append(f"s{i} item {s.get('item')}")
        elif a not in ("talk", "choice", "minigame", "battle", "deliver"):
            bad.append(f"s{i} action {a}")
        if a == "choice":
            ch = s.get("choices") or s.get("dialogue", {}).get("choices") or []
            if not ch or all(c.get("req") for c in ch):
                bad.append(f"s{i} no free choice")
        for c in s.get("choices", []):
            for k in c.get("effects", {}).get("give", {}):
                if k not in items:
                    bad.append(f"s{i} give {k}")
        for k in s.get("effects", {}).get("give", {}):
            if k not in items:
                bad.append(f"s{i} give {k}")
    return bad


ev_text = open("data/20_events.json", encoding="utf-8", newline="").read()
st_text = open("data/24_story.json", encoding="utf-8", newline="").read()
gates = json.loads(st_text)["lore_gate"]
for tag in sys.argv[1:]:
    region = tag.rsplit("_", 1)[0]
    raw = load(f"{D}/_raw/{tag}.json") if not os.path.exists(f"{D}/{tag}.json") else None
    if raw is not None:
        txt = raw.get("response", "")
        d = json.loads(txt[txt.index("{"):txt.rindex("}") + 1])
    else:
        d = load(f"{D}/{tag}.json")
    fix(d, tag)
    problems = {}
    for e in d["events"]:
        region = e.get("trigger", {}).get("region", region)
        b = check(e, region)
        if b:
            problems[e["id"]] = b
        e["type"] = "event"
        hid = e["id"][len("ev_"):]
        e["tier"] = her.get(hid, {}).get("tier", e.get("tier", 1))
        e.setdefault("lore", "역사")
        e["route_free"] = True
        e.setdefault("deadline_days", 30)
        fs = e.setdefault("fail_safe", {"mode": "time_decay", "text": "고을 사람들이 일을 대신 마무리했다."})
        fs["low_reward"] = True
    json.dump(d, open(f"{D}/{tag}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if problems:
        print("HOLD", tag, problems)
        continue
    add = ""
    for e in d["events"]:
        if f'"{e["id"]}"' in ev_text:
            continue
        s = json.dumps(e, ensure_ascii=False, indent=2)
        add += ",\r\n" + "\n".join("    " + ln for ln in s.split("\n")).replace("\n", "\r\n")
        hid = e["id"][len("ev_"):]
        if her[hid]["tier"] >= 2 and hid not in gates and hid not in NO_GATE:
            gates[hid] = e["id"]
            k = st_text.index("{", st_text.index('"lore_gate": {')) + 1
            st_text = st_text[:k] + f'\r\n    "{hid}": "{e["id"]}",' + st_text[k:]
    k = ev_text.index('\r\n  ],\r\n  "main_scenarios"')
    ev_text = ev_text[:k] + add + ev_text[k:]
    json.loads(ev_text), json.loads(st_text)
    print("merged", tag, len(d["events"]))
open("data/20_events.json", "w", encoding="utf-8", newline="").write(ev_text)
open("data/24_story.json", "w", encoding="utf-8", newline="").write(st_text)
