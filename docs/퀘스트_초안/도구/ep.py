"""ep.py CODE N [메모] : 설계표(docs/퀘스트_연계_설계표.md)의 CODE 연작 N편을 agy 에 요청하고, 검사·출력한다"""
import json, os, re, subprocess, sys
sys.stdout.reconfigure(encoding="utf-8")
os.chdir(r"C:\Users\USER\Desktop\koreanmap\game")
D = "docs/퀘스트_초안"
code, n = sys.argv[1], int(sys.argv[2])
memo = sys.argv[3] if len(sys.argv) > 3 else ""


def load(p):
    return json.load(open(p, encoding="utf-8-sig"))


her = {r["id"]: r for r in load("data/01_heritage.json")["heritage"]}
design = open("docs/퀘스트_연계_설계표.md", encoding="utf-8").read()
row = next(l for l in design.split("\n") if l.startswith(f"| {code} |"))
cells = [c.strip() for c in row.strip().strip("|").split("|")]
_, region_name, order, theme, marks = cells
steps = [(m.group(1), bool(m.group(3))) for m in re.finditer(r"(her_[a-z0-9_]+)\((\d)\)(★?)", order)]
hid, is_branch = steps[n - 1]
h = her[hid]
last = n == len(steps)
reg = h["region"]
effort = "xhigh" if (h["tier"] >= 4 or is_branch or (last and n > 1)) else "high"
base_md = next(f for f in sorted(os.listdir(f"{D}/요청")) if f.startswith(reg + "_"))
ids_part = "## 쓸 수 있는 id" + open(f"{D}/요청/{base_md}", encoding="utf-8").read().split("## 쓸 수 있는 id")[1].split("## 산출물 형식")[0]
path = f"{D}/{code}.json"
draft = load(path) if os.path.exists(path) else {"events": [], "notes": []}
eid = "ev_" + hid
draft["events"] = [e for e in draft["events"] if e["id"] != eid]
order_ids = ["ev_" + i for i, _ in steps]
prev = ""
for e in draft["events"]:
    prev += f"- {e['name']}: " + " → ".join(f"[{s['action']}] {s.get('text','')}" for s in e["stages"]) + "\n"
trigger = {"region": reg, "rank_min": 1} if n == 1 else {"region": reg, "req_flag": f"fl_{code}_{n-1}"}
flagtxt = f"마지막 단계가 끝날 때 반드시 `fl_{code}_{n}` 을 남긴다(마지막이 talk 면 그 단계 effects.flag, choice 면 **모든** 선택지 effects.flag 에)."
if is_branch:
    flagtxt += f" **이 편은 갈래 편**: 갈래는 [{marks}]. 선택지(choice) 단계에서 모든 선택지가 `fl_{code}_a`(앞의 길) 또는 `fl_{code}_b`(뒤의 길) 중 하나를 함께 남긴다. 조건 없는 기본 선택지는 b."
elif last and any(b for _, b in steps):
    flagtxt += f" **이 편은 갈래 회수 편**: 앞선 갈래 [{marks}] 에 따라 `req: {{\"flag\":\"fl_{code}_a\"}}` / `fl_{code}_b` 를 단 대사 줄을 각각 2줄 이상 넣고, 덤 보상 선택지도 갈래별로 하나씩 둔다(조건 없는 기본 선택지도)."
tier_rule = {1: "1등급: 연작의 도입. talk 만 2~3단계, 선택지 없이 마지막 단계 effects 에 give(소품 1개)·knowledge_xp 로 바로 보상.",
             2: "2등급: 3~4단계, 전투 또는 미니게임 1개 이상 필수, 선택지 1개.",
             3: "3등급: 4~5단계, 전투와 미니게임 + 물품 제출(deliver) + 선택지.",
             4: "4등급: 5~6단계, 전투·미니게임·제출 모두 + 선택지. 전투는 2~3웨이브.",
             5: "5등급: 5~6단계, 전투·미니게임·제출 모두 + 선택지. 전투는 3웨이브."}[h["tier"]]
req = f"""# 유산 탐험 퀘스트 — 연작 `{code}` {n}/{len(steps)}편 (딱 한 편)

먼저 읽을 것: `docs/퀘스트_제작_지침.md`(규격), `docs/대사_작성_지침.md`(어조), 줄 스키마 레퍼런스 `docs/퀘스트_초안/MAP_08_시범.json`(구조만 따르고 문장·사건은 베끼지 말 것).
셸 명령은 쓰지 말고 파일 읽기·검색 도구만 사용. 파일을 만들지 말고 최종 답변 전체를 순수 JSON 하나로만 출력.

## 연작 설계 (바꾸지 말 것)
- 권역: {region_name}({reg}). 연작을 묶는 사건: **{theme}**
- 전체 순서: {" → ".join(f"{her[i]['name']}({her[i]['tier']}등급)" for i, _ in steps)}

## 이번 편
- id `{eid}`, 유산 `{hid}` **{h['name']}** (유산 노드 `{h['node']}`, {h['tier']}등급, 분류 {h['category']}), 마지막 단계는 이 유산 노드에서 끝낸다.
- 유산 설명: {h['desc']}
- `trigger`: {json.dumps(trigger)} / `tier`: {h['tier']} / `route_free`: true / `lore`: "창작" 또는 "역사"·"설화"
- `reward`: {{"item":"{h['reward']}","knowledge_xp":{{소량}}}} — 금액은 쓰지 않는다.
- `fail_safe`: {{"mode":"time_decay","low_reward":true,"text":"…"}}
- {tier_rule}
- {flagtxt}
{"- 추가 지시: " + memo if memo else ""}

## 앞선 편 (인물·물건을 이어받되 같은 구조·말투·사건을 되풀이하지 말 것)
{prev or "(없음 — 첫 편. 이 사건의 씨앗을 분명히 심어 다음 편이 궁금하게 끝낼 것)"}

## 선택지 구성 (선택 단계가 있는 편)
- 주인공 계통 선택지만 늘어놓지 말 것. 4~6개를 아래에서 섞는다. 편마다 조합을 다르게.
  (가) 특정 지식 선택지 1~2개: 그 지식으로만 할 수 있는 구체적 해법. 예술 ye(그림·노래·장단·글씨), 공 gong(수리·제작·땜질), 농 nong(날씨·땅·작물), 사 sa(기록·관찰), 상 sang(흥정·장부), 유·불·선. `req: {{"knowledge":{{"ye":2}}}}`. 보상은 그 해법에 어울리는 특별한 것(gift_·bk_ 계열 1개, 또는 관련 재료 2~3개) + `knowledge_xp` 로 그 지식 성장.
  (나) 가치관 선택: 선택지 effects 대부분에 `value: {{"jabi":1}}` 처럼 그 행동이 드러내는 가치관 1개를 남긴다(uiri 의리, silri 실리, wonchik 원칙, jabi 자비, jayu 자유, tamgu 탐구). 편 안에서 서로 다른 가치관이 갈리게.
  (다) 두 편에 한 번꼴로 가치관이 쌓여야 열리는 선택지: `req: {{"value":{{"jabi":2}}}}` (2등급 2, 3등급 3, 4~5등급 4). 그 사람다움이 드러나는 해법과 구별되는 보상.
  (라) 직업·동료 혼합 `any` 선택지 0~2개, 조건 없는 기본 선택지 1개(필수).
- 1등급 도입 편은 선택지를 두지 않는다.

## 말투·유머
- 주인공 대사 끝맺음을 되풀이하지 말 것("~해 볼게요"는 편당 1번까지). 짧은 대꾸·되묻기·혼잣말·결심을 섞는다.
- 인물마다 말투를 다르게(사투리 기운, 말 빠르기, 존대 수준). 한 인물의 비유·말버릇은 편당 1번까지만.
- 유머는 서민 인물(장수·사공·주모·일꾼·농부)에게 해학·익살·말장난으로 가끔. 모든 편에 넣지 말고, 넣더라도 한두 마디. 스님·관리·선비는 대체로 담백하게.

## 품질 기준
- 이 유산·이 고을에서만 일어날 사건. 유산 설명의 실제 소재를 갈등 핵심에. 인물 1~2명은 직업·원하는 것·말버릇이 분명하게.
- "마을 어른이 도움을 청한다" 틀, "귀한 인연", "큰 도움", "뜻깊은", "선조의 지혜" 류 상투구와 교훈조 마무리 금지. 유머나 긴장 중 하나 필수.
- 인물 대사에 "경기 북부" 같은 게임용 권역 이름, "3부작·연작·퀘스트" 같은 게임 밖 말을 쓰지 않는다.
- 앞 줄에서 말하지 않은 사실을 뒤에서 아는 것처럼 말하지 않는다(물건의 모양·도장·숫자까지 앞뒤 일치).
- hero_variants(merchant/eosa/dosa)는 어휘가 아니라 반응의 초점이 다르게. 설명에 없는 연도·인물 행적을 사실처럼 단정하지 않는다.
- 2등급 이상: 직업·지식·동료 혼합 선택지(`any`: class / knowledge / kin) 하나 이상 + 조건 없는 기본 선택지.

{ids_part}
## 산출물
`{{"events":[이벤트 1개],"notes":["확인필요·가정"]}}`
"""
used = sorted(set(re.findall(r"npc:[a-z_]+:([^\"@]+)", open("data/20_events.json", encoding="utf-8").read() + json.dumps(draft, ensure_ascii=False))))
req += "\n## 이미 쓴 인물 이름 (이 연작에 이어 나오는 인물이 아니면 같은 이름을 새로 짓지 말 것)\n" + ", ".join(used) + "\n"
rel = f"{D}/요청/{code}_{n}.md"
open(rel, "w", encoding="utf-8").write(req)
if os.environ.get("EP_REUSE") != "1":
    agy = r"C:\Users\USER\AppData\Local\Microsoft\WinGet\Packages\Google.AntigravityCLI_Microsoft.Winget.Source_8wekyb3d8bbwe\agy.exe"
    prompt = f"Read the file {rel} and follow its instructions exactly. Do not run shell commands (use only file read/search tools). Do not create or edit files. Your whole final answer must be the single pure JSON object the file asks for."
    r = subprocess.run([agy, "-p", prompt, "--mode", "plan", "--effort", effort, "--print-timeout", "20m", "--output-format", "json"],
                       input="", capture_output=True, text=True, encoding="utf-8", errors="replace")
    os.makedirs(f"{D}/_raw", exist_ok=True)
    open(f"{D}/_raw/{code}_{n}.json", "w", encoding="utf-8").write(r.stdout)
out = open(f"{D}/_raw/{code}_{n}.json", encoding="utf-8").read()
try:
    o = json.loads(out[out.index("{"):])
    txt = o.get("response", "")
    d = json.loads(txt[txt.index("{"):txt.rindex("}") + 1])
except Exception as ex:
    print("FAIL", ex, out[:800])
    sys.exit(1)
e = d["events"][0]
draft["events"].append(e)
draft["events"].sort(key=lambda x: order_ids.index(x["id"]) if x["id"] in order_ids else 99)
draft["notes"] += d.get("notes", [])
json.dump(draft, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)

# 검사: id·flag
bad = []
if e["id"] != eid:
    bad.append("id " + e["id"])
last_s = e["stages"][-1]
need = f"fl_{code}_{n}"


def flags(fx):
    f = (fx or {}).get("flag", [])
    return [f] if isinstance(f, str) else f


if need not in flags(last_s.get("effects")):
    ch = last_s.get("choices") or []
    if not ch or not all(need in flags(c.get("effects")) for c in ch):
        bad.append("missing " + need)
if is_branch:
    for s in e["stages"]:
        for c in s.get("choices", []):
            if not ({f"fl_{code}_a", f"fl_{code}_b"} & set(flags(c.get("effects")))):
                bad.append("branch flag missing: " + c.get("id", ""))
if last_s.get("node") != h["node"]:
    bad.append("last node " + str(last_s.get("node")))
print("==", e["id"], e.get("name"), "tier", e.get("tier"), e.get("trigger"), "effort", effort)
for s in e["stages"]:
    print(" -", s["node"], s["action"], s.get("text"), s.get("item") or s.get("minigame") or s.get("waves") or "")
    dl = list(s.get("dialogue", {}).get("lines", []))
    for k in ("battle_dialogue", "minigame_dialogue", "deliver_dialogue"):
        for v in s.get(k, {}).values():
            if isinstance(v, list):
                dl += v
    for l in dl:
        hv = l.get("hero_variants", {})
        print("     ", l.get("who"), ":", l.get("text"), (f"  [{l['req']}]" if l.get("req") else ""))
        if hv and os.environ.get("EP_FULL") == "1":
            print("        어사:", hv.get("eosa"), "| 도사:", hv.get("dosa"))
    for c in s.get("choices", []):
        print("     >", c.get("text"), c.get("req", ""), c.get("effects", {}).get("flag"), c.get("effects", {}).get("give", ""), "/", c.get("effects", {}).get("note", ""))
    if s.get("effects"):
        print("     효과", s["effects"])
print("CHECK", bad or "ok")
print("NOTES", len(d.get("notes", [])))
