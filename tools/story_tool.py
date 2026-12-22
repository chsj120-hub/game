#!/usr/bin/env python3
"""대화·서사 편집 도구 (data/24_story.json 직접 읽기·쓰기)

  python3 tools/story_tool.py list [--kind recruit|promotion|gear|recipe|lore|bond] [--status draft|edited|final]
  python3 tools/story_tool.py show q_cp_chakho                 서사 전체를 대본처럼 출력 (quest: 접두 생략 가능)
  python3 tools/story_tool.py export [--out docs/대화_서사.xlsx]  data/24_story.json → 엑셀 내보내기(대사·선택지 한 줄씩)
  python3 tools/story_tool.py import [docs/대화_서사.xlsx] [--check]  엑셀에서 바뀐 줄만 data/24_story.json 에 직접 반영
  python3 tools/story_tool.py status q_cp_chakho final [--check]  서사 status(draft|edited|final) 직접 변경
  python3 tools/story_tool.py check                            data/ 무결성 검증(tools/validate_data.py)

원칙: data/24_story.json 이 단일 원본이다. data_src/story/edits · gen_story.py 를 거치지 않는다.
import 는 엑셀에서 바뀐 칸만 해당 줄에 반영하며, 엑셀에 없는 필드(hero_variants·glossary_refs·reaction.illust_sfx 등)는 보존한다.
"""
import argparse
import copy
import json
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent / "db15"))
from common import DATA, ROOT, load_fmt, save_fmt  # noqa: E402

STORY_PATH = DATA / "24_story.json"
HEAD = [
    "key", "part", "idx", "row", "who/choice_id", "text",
    "req(JSON)", "effects(JSON)", "result", "status", "title",
    # 확장 대사 줄(docs/대사_작성_지침.md) — 비우면 기본 줄
    "line_id", "role_type", "emotion", "sfx", "anim", "follow_up",
    "illust_id", "illust_prompt", "scene_desc",
]
EXT = HEAD[11:]
VALID_STATUS = ("draft", "edited", "final")
_RE_LINE = re.compile(r"^line(\d+)$")
_RE_CHOICE = re.compile(r"^choice(\d+)$")


def _s(v):
    return "" if v is None else str(v).replace("\r\n", "\n")


def _clip(s, n=36):
    s = _s(s).replace("\n", " ")
    return s if len(s) <= n else s[:n - 1] + "…"


def line_ext(ln):
    rc = ln.get("reaction") if isinstance(ln.get("reaction"), dict) else {}
    il = ln.get("illust") if isinstance(ln.get("illust"), dict) else {}
    return [
        _s(ln.get("line_id", "")),
        _s(ln.get("role_type", "")),
        _s(ln.get("emotion", "")),
        _s(rc.get("sfx", "")),
        _s(rc.get("anim", "")),
        _s(rc.get("follow_up", "")),
        _s(il.get("illust_id") or "") if il.get("needed") else "",
        _s(il.get("illust_prompt", "")),
        _s(ln.get("scene_desc", "")),
    ]


def line_from_row(who, text, ext):
    """엑셀 한 줄 → 새 대사 줄(빈 칸은 넣지 않음)"""
    lid, rt, emo, sfx, anim, fu, iid, ipr, sd = [_s(x).strip() for x in (list(ext) + [""] * len(EXT))[:len(EXT)]]
    ln = {"who": _s(who), "text": _s(text)}
    if lid:
        ln = {"line_id": lid, **ln}
    if rt:
        ln["role_type"] = rt
    if emo:
        ln["emotion"] = emo
    rc = {k: v for k, v in (("sfx", sfx), ("anim", anim), ("follow_up", fu)) if v}
    if rc:
        ln["reaction"] = rc
    if iid or ipr:
        ln["illust"] = {"needed": bool(iid), "illust_id": iid or None, "illust_prompt": ipr}
    if sd:
        ln["scene_desc"] = sd
    return ln


def apply_line_diff(old, new_who, new_text, new_ext):
    """기존 대사 줄(old)과 엑셀 값 비교 → 바뀐 칸만 반영한 새 dict 와 변경 필드 목록 반환.
    엑셀에 없는 필드(hero_variants, glossary_refs, reaction.illust_sfx 등)는 그대로 보존한다."""
    old_who = _s(old.get("who", ""))
    old_text = _s(old.get("text", ""))
    old_ext = [_s(x).strip() for x in line_ext(old)]
    cur_ext = [_s(x).strip() for x in (list(new_ext) + [""] * len(EXT))[:len(EXT)]]

    changed = []
    ln = copy.deepcopy(old)
    if new_who != old_who:
        ln["who"] = new_who
        changed.append("who")
    if new_text != old_text:
        ln["text"] = new_text
        changed.append("text")

    ext_diff = {name: (old_ext[i] != cur_ext[i]) for i, name in enumerate(EXT)}
    ext_val = {name: cur_ext[i] for i, name in enumerate(EXT)}

    if ext_diff["line_id"]:
        changed.append("line_id")
        if ext_val["line_id"]:
            if "line_id" in ln:
                ln["line_id"] = ext_val["line_id"]
            else:
                ln = {"line_id": ext_val["line_id"], **ln}
        else:
            ln.pop("line_id", None)

    for k in ("role_type", "emotion", "scene_desc"):
        if ext_diff[k]:
            changed.append(k)
            if ext_val[k]:
                ln[k] = ext_val[k]
            else:
                ln.pop(k, None)

    if any(ext_diff[k] for k in ("sfx", "anim", "follow_up")):
        rc = dict(ln.get("reaction") or {})
        for k in ("sfx", "anim", "follow_up"):
            if ext_diff[k]:
                changed.append(f"reaction.{k}")
                if ext_val[k]:
                    rc[k] = ext_val[k]
                else:
                    rc.pop(k, None)
        if rc:
            ln["reaction"] = rc
        else:
            ln.pop("reaction", None)

    if ext_diff["illust_id"] or ext_diff["illust_prompt"]:
        if ext_diff["illust_id"]:
            changed.append("illust.illust_id")
        if ext_diff["illust_prompt"]:
            changed.append("illust.illust_prompt")
        iid, ipr = ext_val["illust_id"], ext_val["illust_prompt"]
        if iid or ipr:
            ln["illust"] = {"needed": bool(iid), "illust_id": iid or None, "illust_prompt": ipr}
        else:
            ln.pop("illust", None)

    return ln, changed


def apply_choice_diff(old, new_id, new_text, new_req, new_fx, new_res):
    """기존 선택지(old)와 엑셀 값 비교 → 바뀐 칸만 반영한 새 dict 와 변경 필드 목록 반환."""
    changed = []
    ch = copy.deepcopy(old)
    if new_id != _s(old.get("id", "")):
        ch["id"] = new_id
        changed.append("id")
    if new_text != _s(old.get("text", "")):
        ch["text"] = new_text
        changed.append("text")
    old_req = old.get("req") if isinstance(old.get("req"), dict) else {}
    if new_req != old_req:
        changed.append("req")
        if new_req:
            ch["req"] = new_req
        else:
            ch.pop("req", None)
    old_fx = old.get("effects") if isinstance(old.get("effects"), dict) else {}
    if new_fx != old_fx:
        changed.append("effects")
        if new_fx:
            ch["effects"] = new_fx
        else:
            ch.pop("effects", None)
    if new_res != _s(old.get("result", "")):
        changed.append("result")
        if new_res:
            ch["result"] = new_res
        else:
            ch.pop("result", None)
    return ch, changed


def choice_from_row(cid, text, req, fx, res):
    ch = {"id": cid, "text": text}
    if req:
        ch["req"] = req
    if fx:
        ch["effects"] = fx
    if res:
        ch["result"] = res
    return ch


def story():
    return json.loads(STORY_PATH.read_text(encoding="utf-8"))


def kind_of(key):
    q = key.split(":", 1)[-1]
    if q.startswith("promo_"):
        return "promotion"
    if q.startswith("q_cp_"):
        return "recruit"
    if q.startswith("q_rcp_"):
        return "recipe"
    if q.startswith("q_lore_"):
        return "lore"
    if q.startswith(("bond_", "q_bond_")):
        return "bond"
    return "gear"


def norm(key):
    return key if key.startswith("quest:") else "quest:" + key


def parts(nv):
    if "intro" in nv:
        yield "intro", -1, nv["intro"]
    for i, s in enumerate(nv.get("steps", [])):
        yield "step", i, s
    if "outro" in nv:
        yield "outro", -1, nv["outro"]


def speaker(who):
    if who.startswith("npc:"):
        return who.split(":", 2)[-1]
    return who


def cmd_list(a):
    d = story()
    rows = [(k, v) for k, v in d["narratives"].items() if (not a.kind or kind_of(k) == a.kind) and (not a.status or v.get("status") == a.status)]
    for k, v in rows:
        print(f"{v.get('status', ''):7} {kind_of(k):9} {k:40} {v.get('title', '')}")
    print(f"— {len(rows)}건")


def cmd_show(a):
    d = story()
    key = norm(a.key)
    nv = d["narratives"].get(key)
    if not nv:
        sys.exit(f"없음: {key}")
    q = next((x for x in d["quests"] if "quest:" + x["id"] == key), None)
    print(f"■ {nv.get('title', '')}  [{nv.get('status')}]  {key}")
    if q:
        print(f"  동선: {' → '.join(q['route'])}")
    for part, i, sc in parts(nv):
        print(f"\n── {part}{'' if i < 0 else ' ' + str(i + 1)}  (배경 {sc.get('bg', '')})")
        for ln in sc.get("lines", []):
            tags = []
            if ln.get("emotion"):
                tags.append(ln["emotion"])
            if (ln.get("illust") or {}).get("needed"):
                tags.append(f"illust:{ln['illust'].get('illust_id')}")
            tag = f" [{' · '.join(tags)}]" if tags else ""
            print(f"  {speaker(ln['who'])}{tag}: {ln['text']}")
        for c in sc.get("choices", []):
            req = json.dumps(c.get("req", {}), ensure_ascii=False)
            print(f"   ▷ [{c['id']}] {c['text']}   조건 {req}")
            if c.get("result"):
                print(f"       → {c['result']}")


def export_rows(d):
    rows = [HEAD]
    for key, nv in d["narratives"].items():
        for part, i, sc in parts(nv):
            for li, ln in enumerate(sc.get("lines", [])):
                rows.append([key, part, i, f"line{li}", ln["who"], ln["text"], "", "", "", nv.get("status", ""), nv.get("title", "")] + line_ext(ln))
            for ci, c in enumerate(sc.get("choices", [])):
                rows.append([key, part, i, f"choice{ci}", c["id"], c["text"], json.dumps(c.get("req", {}), ensure_ascii=False),
                             json.dumps(c.get("effects", {}), ensure_ascii=False), c.get("result", ""), nv.get("status", ""), nv.get("title", "")] + [""] * len(EXT))
    return rows


def cmd_export(a):
    import xlsx_io
    out_arg = a.out or "docs/대화_서사.xlsx"
    out = Path(out_arg) if Path(out_arg).is_absolute() else ROOT / out_arg
    rows = export_rows(story())
    xlsx_io.write(str(out), [("서사", rows)], widths={"서사": [30, 7, 5, 8, 26, 80, 30, 40, 40, 8, 30, 10, 10, 10, 16, 12, 40, 18, 50, 50]})
    print(f"내보냄: {out} ({len(rows) - 1}줄)")


def _resolve_path(path_arg):
    p = Path(path_arg)
    if p.exists():
        return p
    p2 = ROOT / path_arg
    if p2.exists():
        return p2
    sys.exit(f"파일 없음: {path_arg}")


def _parse_json_obj(raw, row_no, col_name, errs):
    s = _s(raw).strip()
    if not s:
        return {}
    try:
        val = json.loads(s)
    except json.JSONDecodeError as e:
        errs.append(f"{row_no}행 {col_name} JSON 오류: {e.msg}")
        return None
    if not isinstance(val, dict):
        errs.append(f"{row_no}행 {col_name} 는 JSON 객체({{...}})여야 합니다.")
        return None
    return val


def cmd_import(a):
    import xlsx_io
    xlsx_path = _resolve_path(a.path)
    sh = xlsx_io.read(str(xlsx_path))
    rows = sh.get("서사") or (next(iter(sh.values())) if sh else [])
    if not rows:
        sys.exit(f"시트가 비어 있습니다: {xlsx_path}")
    if [_s(x).strip() for x in rows[0][:6]] != HEAD[:6]:
        sys.exit(f"헤더 형식이 다릅니다: 기대 {HEAD[:6]}, 실제 {rows[0][:6]}")

    d, fmt = load_fmt(STORY_PATH)
    narratives = d.get("narratives", {})
    errs = []
    unknown_keys = []
    seen_rows = {}
    meta_status = {}
    meta_title = {}
    changes = []         # (key, where, fields_desc)
    changed_content = set()
    changed_keys = set()

    for row_no, raw_r in enumerate(rows[1:], start=2):
        r = (list(raw_r) + [""] * len(HEAD))[:len(HEAD)]
        key = _s(r[0]).strip()
        if not key:
            continue
        if key not in narratives:
            if key not in unknown_keys:
                unknown_keys.append(key)
            continue

        part = _s(r[1]).strip()
        idx_raw = _s(r[2]).strip()
        kind = _s(r[3]).strip()
        who_raw, text_raw, req_raw, fx_raw, res_raw, status_raw, title_raw = r[4:11]
        ext_raw = r[11:]

        if part not in ("intro", "step", "outro"):
            errs.append(f"{row_no}행 ({key}): 알 수 없는 part '{part}'")
            continue
        if part == "step":
            try:
                idx = int(idx_raw)
            except ValueError:
                errs.append(f"{row_no}행 ({key}): step idx 가 숫자가 아님 '{idx_raw}'")
                continue
        else:
            idx = -1

        row_id = (key, part, idx, kind)
        if row_id in seen_rows:
            errs.append(f"{row_no}행 ({key} {part}[{idx}] {kind}): {seen_rows[row_id]}행과 중복")
            continue
        seen_rows[row_id] = row_no

        nv = narratives[key]
        if part == "step":
            steps = nv.get("steps", [])
            if not (0 <= idx < len(steps)):
                errs.append(f"{row_no}행 ({key}): step[{idx}] 범위 밖 (현재 {len(steps)}단계)")
                continue
            sc = steps[idx]
            where = f"step[{idx}] {kind}"
        else:
            if part not in nv or not isinstance(nv[part], dict):
                errs.append(f"{row_no}행 ({key}): '{part}' 장면이 없습니다.")
                continue
            sc = nv[part]
            where = f"{part} {kind}"

        # status / title 변경 감지 (같은 서사 안에서 서로 다른 새 값이 충돌하면 오류)
        cur_st = _s(status_raw).strip()
        if cur_st and cur_st != _s(nv.get("status", "")):
            if cur_st not in VALID_STATUS:
                errs.append(f"{row_no}행 ({key}): 잘못된 status '{cur_st}' (가능: {', '.join(VALID_STATUS)})")
            elif key in meta_status and meta_status[key][1] != cur_st:
                errs.append(f"{row_no}행 ({key}): status 충돌 '{meta_status[key][1]}'({meta_status[key][0]}행) vs '{cur_st}'")
            else:
                meta_status[key] = (row_no, cur_st)

        cur_ti = _s(title_raw)
        if cur_ti and cur_ti != _s(nv.get("title", "")):
            if key in meta_title and meta_title[key][1] != cur_ti:
                errs.append(f"{row_no}행 ({key}): title 충돌 ({meta_title[key][0]}행 vs {row_no}행)")
            else:
                meta_title[key] = (row_no, cur_ti)

        m_line = _RE_LINE.match(kind)
        m_choice = _RE_CHOICE.match(kind)
        if m_line:
            li = int(m_line.group(1))
            lines = sc.setdefault("lines", [])
            new_who = _s(who_raw)
            new_text = _s(text_raw)
            if li < len(lines):
                old_ln = lines[li]
                new_ln, fields = apply_line_diff(old_ln, new_who, new_text, ext_raw)
                if fields:
                    lines[li] = new_ln
                    detail = ", ".join(fields)
                    if "text" in fields:
                        detail += f': "{_clip(old_ln.get("text", ""))}" → "{_clip(new_text)}"'
                    changes.append((key, where, detail))
                    changed_content.add(key)
                    changed_keys.add(key)
            elif li == len(lines):
                new_ln = line_from_row(new_who, new_text, ext_raw)
                lines.append(new_ln)
                changes.append((key, where, f'새 줄 추가: "{_clip(new_text)}"'))
                changed_content.add(key)
                changed_keys.add(key)
            else:
                errs.append(f"{row_no}행 ({key} {where}): 줄 번호 {li} 건너뜀 (현재 {len(lines)}줄)")
        elif m_choice:
            ci = int(m_choice.group(1))
            choices = sc.setdefault("choices", [])
            new_req = _parse_json_obj(req_raw, row_no, "req(JSON)", errs)
            new_fx = _parse_json_obj(fx_raw, row_no, "effects(JSON)", errs)
            if new_req is None or new_fx is None:
                continue
            new_id = _s(who_raw)
            new_text = _s(text_raw)
            new_res = _s(res_raw)
            if ci < len(choices):
                old_ch = choices[ci]
                new_ch, fields = apply_choice_diff(old_ch, new_id, new_text, new_req, new_fx, new_res)
                if fields:
                    choices[ci] = new_ch
                    detail = ", ".join(fields)
                    if "text" in fields:
                        detail += f': "{_clip(old_ch.get("text", ""))}" → "{_clip(new_text)}"'
                    changes.append((key, where, detail))
                    changed_content.add(key)
                    changed_keys.add(key)
            elif ci == len(choices):
                choices.append(choice_from_row(new_id, new_text, new_req, new_fx, new_res))
                changes.append((key, where, f'새 선택지 추가 [{new_id}]: "{_clip(new_text)}"'))
                changed_content.add(key)
                changed_keys.add(key)
            else:
                errs.append(f"{row_no}행 ({key} {where}): 선택지 번호 {ci} 건너뜀 (현재 {len(choices)}개)")
        else:
            errs.append(f"{row_no}행 ({key}): 알 수 없는 row '{kind}' (lineN 또는 choiceN)")

    if errs:
        print(f"✗ 엑셀 오류 {len(errs)}건 — data/24_story.json 을 수정하지 않았습니다:")
        for e in errs[:30]:
            print(f"  - {e}")
        if len(errs) > 30:
            print(f"  … 외 {len(errs) - 30}건")
        sys.exit(1)

    for key, (_, new_st) in meta_status.items():
        old_st = narratives[key].get("status", "")
        narratives[key]["status"] = new_st
        changes.append((key, "meta", f"status: {old_st} → {new_st}"))
        changed_keys.add(key)

    for key, (_, new_ti) in meta_title.items():
        old_ti = narratives[key].get("title", "")
        narratives[key]["title"] = new_ti
        changes.append((key, "meta", f'title: "{_clip(old_ti)}" → "{_clip(new_ti)}"'))
        changed_keys.add(key)

    # draft 서사의 대사·선택지를 고쳤고 status 를 따로 지정하지 않았으면 edited 로 자동 승격 (final 은 유지)
    for key in sorted(changed_content):
        if key not in meta_status and narratives[key].get("status") == "draft":
            narratives[key]["status"] = "edited"
            changes.append((key, "meta", "status: draft → edited"))

    if unknown_keys:
        print(f"[주의] data/24_story.json 에 없는 서사 키 {len(unknown_keys)}건 건너뜀: {', '.join(unknown_keys[:5])}"
              + (" …" if len(unknown_keys) > 5 else ""))

    if not changes:
        print("바뀐 항목이 없습니다. data/24_story.json 을 수정하지 않았습니다.")
        return

    for key, where, detail in changes[:50]:
        print(f"  - {key} {where} [{detail}]")
    if len(changes) > 50:
        print(f"  … 외 {len(changes) - 50}건")

    if a.check:
        print(f"[--check] 바뀐 항목 {len(changes)}건 · 서사 {len(changed_keys)}건 (파일은 쓰지 않음)")
        return

    save_fmt(STORY_PATH, d, fmt)
    print(f"✓ 반영 완료: 바뀐 항목 {len(changes)}건 · 서사 {len(changed_keys)}건 → data/24_story.json  (다음: python3 tools/validate_data.py)")


def cmd_status(a):
    d, fmt = load_fmt(STORY_PATH)
    key = norm(a.key)
    nv = d.get("narratives", {}).get(key)
    if not nv:
        sys.exit(f"없음: {key}")
    old = nv.get("status", "")
    if old == a.status:
        print(f"바뀐 항목이 없습니다 ({key}: 이미 '{old}').")
        return
    if a.check:
        print(f"[--check] {key}: status {old} → {a.status} (파일은 쓰지 않음)")
        return
    nv["status"] = a.status
    save_fmt(STORY_PATH, d, fmt)
    print(f"✓ {key}: status {old} → {a.status} → data/24_story.json")


def cmd_check(_a):
    r = subprocess.run([sys.executable, str(ROOT / "tools" / "validate_data.py")], cwd=ROOT, capture_output=True, text=True)
    out = (r.stdout + r.stderr).strip()
    if out:
        print("\n".join(out.splitlines()[-10:]))
    if r.returncode:
        sys.exit(r.returncode)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("list", help="data/24_story.json 서사 목록")
    p.add_argument("--kind")
    p.add_argument("--status")
    p = sub.add_parser("show", help="서사 전체 대본 출력")
    p.add_argument("key")
    p = sub.add_parser("export", help="data/24_story.json → 엑셀 내보내기")
    p.add_argument("--out")
    p = sub.add_parser("import", help="엑셀에서 바뀐 줄만 data/24_story.json 에 직접 반영")
    p.add_argument("path", nargs="?", default="docs/대화_서사.xlsx")
    p.add_argument("--check", action="store_true", help="파일을 쓰지 않고 바뀔 내용만 보고")
    p = sub.add_parser("status", help="서사 status(draft|edited|final) 직접 변경")
    p.add_argument("key")
    p.add_argument("status", choices=VALID_STATUS)
    p.add_argument("--check", action="store_true", help="파일을 쓰지 않고 바뀔 내용만 보고")
    sub.add_parser("check", help="tools/validate_data.py 실행")
    a = ap.parse_args()
    {"list": cmd_list, "show": cmd_show, "export": cmd_export, "import": cmd_import, "status": cmd_status, "check": cmd_check}[a.cmd](a)


if __name__ == "__main__":
    main()
