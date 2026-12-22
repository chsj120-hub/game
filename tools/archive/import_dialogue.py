"""대사 원고(build_out) → 퀘스트 서사 편집 파일.

원고 폴더 data_src/story/build_out/*.json (파일 하나 = 퀘스트 하나, 또는 목록)
  {"quest_id": "q_…", "name": "…", "scene_desc": "장면 묘사",
   "dialogues": [확장 대사 줄…],            ← part(기본 intro) 장면의 대사
   "part": "intro" | "outro" | "step:<번호>",   (선택)
   "intro": [...], "outro": [...], "steps": {"0": [...], "2": [...]}}   ← 여러 장면을 한 번에 쓸 때(선택)
대사 줄 형식·어조·쉬운 말 규칙: docs/대사_작성_지침.md · data_src/story/dialogue_rules.json

결과: data_src/story/edits/80_build_out.json (gen_story 가 마지막 쪽에 깊은 병합 → 대사(lines)만 바뀌고 배경·선택지는 그대로)
사용: python tools/import_dialogue.py [--check]      (파이프라인 gen_story 앞 단계에서 자동 실행)
"""
import json
import sys

from common import SRC

SRC_DIR = SRC / "story" / "build_out"
OUT = SRC / "story" / "edits" / "80_build_out.json"


def scenes_of(doc):
    """원고 하나 → [(part, step 번호|None, 줄 목록)]"""
    out = []
    if doc.get("dialogues"):
        p = str(doc.get("part", "intro"))
        if p.startswith("step:"):
            out.append(("step", int(p[5:]), doc["dialogues"]))
        else:
            out.append((p, None, doc["dialogues"]))
    for p in ("intro", "outro"):
        if isinstance(doc.get(p), list):
            out.append((p, None, doc[p]))
    st = doc.get("steps")
    if isinstance(st, list):
        st = {str(i): v for i, v in enumerate(st) if v}
    for i, ls in (st or {}).items():
        out.append(("step", int(i), ls))
    return out


def main(check=False):
    files = sorted(SRC_DIR.glob("*.json")) if SRC_DIR.exists() else []
    narr, n_line, errs = {}, 0, []
    for f in files:
        data = json.loads(f.read_text(encoding="utf-8"))
        for doc in data if isinstance(data, list) else [data]:
            qid = doc.get("quest_id", "")
            if not qid:
                errs.append(f"{f.name}: quest_id 없음")
                continue
            nv = narr.setdefault(f"quest:{qid}", {"status": "edited"})
            for part, i, lines in scenes_of(doc):
                if part not in ("intro", "outro", "step"):
                    errs.append(f"{f.name} {qid}: part '{part}' (intro|outro|step:<번호>)")
                    continue
                sc = {"lines": lines}
                if doc.get("scene_desc"):
                    sc["scene_desc"] = doc["scene_desc"]
                if part == "step":
                    nv.setdefault("steps", {})[str(i)] = sc
                else:
                    nv[part] = sc
                n_line += len(lines)
    if errs:
        print("\n".join("[import_dialogue] 오류 " + e for e in errs))
        sys.exit(1)
    print(f"[import_dialogue] 원고 {len(files)}개 · 서사 {len(narr)}건 · 대사 {n_line}줄 → {OUT.relative_to(SRC.parent)}")
    if check:
        return
    if not narr:
        if OUT.exists():
            OUT.unlink()
        return
    OUT.write_text(json.dumps({"_about": "tools/import_dialogue.py 생성(data_src/story/build_out 원고). 직접 고치지 말고 원고를 고치세요.",
                               "narratives": narr}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main("--check" in sys.argv)
