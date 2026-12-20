#!/usr/bin/env python3
"""제미나이가 쓴 퀘스트 JSON(docs/choice_round4 형식)을 게임에 넣기 전에 검사한다. 퀘스트마다 합격/불합격을 표시.

  python tools/check_gemini_quests.py docs/choice_round4/out/quests_out.json
  python tools/check_gemini_quests.py <파일> --quiet      불합격 이유만

합격 기준(docs/choice_round4/제미나이_작업지침.md 와 같음):
 - 단계 3개 · 단계당 대사 4줄 이상 · 퀘스트 전체 대사 20줄 이상(선택 결과 줄 제외)
 - 선택지 3개(서로 다른 가치관 키, req {} 하나 이상), 선택마다 result · result_lines 1~3줄 · outro_lines 1~2줄 · 효과(value·flag·note)
 - 모든 hero 줄에 hero_variants 3종(서로 다르고 기본 줄과도 다름), NPC 줄엔 없음
 - route·bg 는 lookup_nodes.csv 의 id, 화자는 hero | narration | npc:<역할>:<이름>, emotion 은 허용 목록
 - 파일 전체에서 같은 문장 3회 이하(NPC·해설), 같은 퀘스트 안 동일 문장 금지, 8글자 이상 구절 4회 이상 반복 금지
 - 금지어(퀘스트·티어·보스·가치관 등)·이름표 `[...]`·id 노출 금지, 이름 직접 호명 금지(전우치·박문수·김만덕)
"""
import csv
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOOK = ROOT / "docs" / "choice_round3" / "lookup_nodes.csv"
ROLES = {"official", "elder", "traveler", "soldier", "monk", "scholar", "shaman", "merchant", "innkeeper", "fisher"}
EMO = {"neutral", "warm", "serious", "determined", "surprised", "humorous", "sad", "angry"}
VALUES = {"uiri", "silri", "wonchik", "jabi", "jayu", "tamgu"}
BAN = ["퀘스트", "미니게임", "티어", "보스", "가치관", "성향", "노드", "히든", "객주", "수호", "구휼"]
NAMES = ["전우치", "박문수", "김만덕"]
HV = ("merchant", "eosa", "dosa")


def lines_of(q):
    """(위치, 줄) 목록 — 본문, 선택 결과"""
    out = []
    secs = [("intro", q.get("intro"))] + [(f"step{i + 1}", s) for i, s in enumerate(q.get("steps", []))] + [("outro", q.get("outro"))]
    for nm, s in secs:
        if not s:
            continue
        for i, l in enumerate(s.get("lines", [])):
            out.append((f"{nm}.{i + 1}", l, "main"))
        for c in s.get("choices") or []:
            r = c.get("result")
            if r:
                out.append((f"{nm}.{c.get('id')}.result", r, "choice"))
            for k in ("result_lines", "outro_lines"):
                for i, l in enumerate(c.get(k) or []):
                    out.append((f"{nm}.{c.get('id')}.{k}{i + 1}", l, "choice"))
    for i, l in enumerate(q.get("reward_lines") or []):
        out.append((f"reward.{i + 1}", l, "choice"))
    return out


def main():
    a = [x for x in sys.argv[1:] if not x.startswith("--")]
    quiet = "--quiet" in sys.argv
    if not a:
        print(__doc__)
        return 2
    data = json.loads(Path(a[0]).read_text(encoding="utf-8"))
    nodes = {r[0] for r in csv.reader(LOOK.open(encoding="utf-8"))}
    all_text = Counter()
    gram = Counter()
    for q in data:
        for _, l, _k in lines_of(q):
            t = l.get("text", "")
            if l.get("who") != "hero":
                all_text[t] += 1
            for i in range(0, max(0, len(t) - 8)):
                gram[re.sub(r"\s", "", t)[i:i + 8]] += 1
    bad_grams = {g for g, n in gram.items() if n >= 4 and len(g) == 8}
    passed = 0
    for q in data:
        errs = []
        qid = q.get("quest", "?")
        steps = q.get("steps", [])
        if len(steps) != 3:
            errs.append(f"단계 {len(steps)}개(3개여야 함)")
        for i, s in enumerate(steps):
            n = len(s.get("lines", []))
            if n < 4:
                errs.append(f"단계{i + 1} 대사 {n}줄(4줄 이상)")
        main_lines = [x for x in lines_of(q) if x[2] == "main"]
        if len(main_lines) < 20:
            errs.append(f"본문 대사 {len(main_lines)}줄(20줄 이상)")
        for r in (q.get("route") or []):
            if r not in nodes:
                errs.append(f"route 없는 id {r}")
        for nm, s in [("intro", q.get("intro"))] + [(f"step{i + 1}", s) for i, s in enumerate(steps)] + [("outro", q.get("outro"))]:
            if s and s.get("bg") not in nodes:
                errs.append(f"{nm}.bg 없는 id {s.get('bg')}")
        chs = [c for s in steps for c in (s.get("choices") or [])]
        if len(chs) != 3:
            errs.append(f"선택지 {len(chs)}개(3개여야 함)")
        else:
            vs = [next(iter((c.get("effects", {}).get("value") or {"?": 0})), "?") for c in chs]
            if len(set(vs)) != 3 or not set(vs) <= VALUES:
                errs.append(f"가치관 키 문제 {vs}")
            if not any(not c.get("req") for c in chs):
                errs.append("조건 없는 선택지 없음")
            for c in chs:
                e = c.get("effects", {})
                if not (e.get("flag") and e.get("note") and e.get("value")):
                    errs.append(f"{c.get('id')} 효과(value·flag·note) 누락")
                if not c.get("result"):
                    errs.append(f"{c.get('id')} result 없음")
                if not 1 <= len(c.get("result_lines") or []) <= 3:
                    errs.append(f"{c.get('id')} result_lines {len(c.get('result_lines') or [])}줄(1~3)")
                if not 1 <= len(c.get("outro_lines") or []) <= 2:
                    errs.append(f"{c.get('id')} outro_lines {len(c.get('outro_lines') or [])}줄(1~2)")
        if len(steps) == 3 and not (steps[1].get("choices")):
            errs.append("선택지는 단계 2에 있어야 함")
        seen = Counter()
        for pos, l, kind in lines_of(q):
            t = l.get("text", "")
            who = l.get("who", "")
            seen[t] += 1
            if not (who in ("hero", "narration") or (who.startswith("npc:") and who.split(":")[1] in ROLES and len(who.split(":")) == 3)):
                errs.append(f"{pos} 화자 형식 {who}")
            if l.get("emotion") not in EMO:
                errs.append(f"{pos} emotion {l.get('emotion')}")
            if not 12 <= len(t) <= 80:
                errs.append(f"{pos} 길이 {len(t)}자")
            if re.search(r"[\[【].*?[\]】]|\bq_\w+|\bc_\w+", t):
                errs.append(f"{pos} 꼬리표·id 노출")
            for w in BAN:
                if w in t:
                    errs.append(f"{pos} 금지어 {w}")
            if any(nm in t for nm in NAMES):
                errs.append(f"{pos} 이름 호명")
            if who == "hero":
                hv = l.get("hero_variants") or {}
                if not all(hv.get(k) for k in HV):
                    errs.append(f"{pos} hero_variants 3종 누락")
                else:
                    if len({hv[k] for k in HV}) < 3 or t in hv.values():
                        errs.append(f"{pos} 변주가 서로/기본과 같음")
                    for k in HV:
                        for w in BAN:
                            if w in hv[k]:
                                errs.append(f"{pos} {k} 금지어 {w}")
            elif l.get("hero_variants"):
                errs.append(f"{pos} NPC 줄에 hero_variants")
            if who != "hero" and all_text[t] > 3:
                errs.append(f"{pos} 같은 문장이 파일 전체 {all_text[t]}회")
            comp = re.sub(r"\s", "", t)
            if any(comp[i:i + 8] in bad_grams for i in range(0, max(0, len(comp) - 8))):
                errs.append(f"{pos} 8글자 이상 구절이 파일 전체 4회 이상 반복")
        for t, n in seen.items():
            if n > 1 and not any(l.get("who") == "hero" for _, l, _k in lines_of(q) if l.get("text") == t):
                errs.append(f"퀘스트 안 같은 문장 {n}회: {t[:24]}")
        for k, v in (q.get("reward") or {}).items():
            pass
        uniq = list(dict.fromkeys(errs))
        ok = not uniq
        passed += ok
        if not quiet or not ok:
            print(("PASS " if ok else "FAIL ") + qid + (f"  ({len(uniq)}건)" if uniq else ""))
            for e in uniq[:8]:
                print("   -", e)
            if len(uniq) > 8:
                print(f"   … 외 {len(uniq) - 8}건")
    print(f"\n합격 {passed} / {len(data)}")
    return 0 if passed == len(data) else 1


if __name__ == "__main__":
    sys.exit(main())
