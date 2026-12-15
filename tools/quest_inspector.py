#!/usr/bin/env python3
"""대동여지도 시각적 퀘스트·시나리오·미디어(일러스트/효과음/영상) 점검·편집기.

사용법:
  python tools/quest_inspector.py --build          # docs/quest_inspector.html 생성
  python tools/quest_inspector.py --serve          # 로컬 HTTP 서버(8765)로 열기 · 즉시 저장 지원
  python tools/quest_inspector.py --apply          # data_src/story/inspector_edits.json 반영 & HTML 재생성
"""
import argparse
import functools
import http.server
import json
import secrets
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
DOCS = ROOT / "docs"
ASSETS = ROOT / "assets"
EDITS_PATH = ROOT / "data_src" / "story" / "inspector_edits.json"
OUT_HTML = DOCS / "quest_inspector.html"

SFX_ALIAS = {
    "se_paper_rustle": "page_turn",
    "se_sword_draw": "hit",
    "se_drum_hit": "battle_start",
    "se_chime": "discover_gong",
    "se_illust_chime_soft": "se_wind_chime",
    "se_illust_heritage_resonance": "discover_gong",
    "se_illust_folktale_chime": "se_wind_chime",
    "se_illust_comic_pop": "ui_click",
    "se_illust_compass_chime": "se_scroll_open",
    "se_illust_sesi_chime": "se_drum_soft",
    "se_illust_craft_reuse": "ui_click",
    "se_illust_page_turn_chime": "page_turn",
}
EMOTION_EXPR = {
    "neutral": "",
    "warm": "joy",
    "serious": "think",
    "determined": "resolve",
    "surprised": "surprise",
    "humorous": "cheer",
    "sad": "sad",
    "angry": "angry",
}
FLOW_VIDEO_SLOTS = {
    "sc_nation_joun_sea_loop": {"id": "vid_nat_joun_ending", "title": "김만덕 진엔딩: 제주 포구 아침 햇살"},
    "sc_nation_tongsinsa": {"id": "vid_nat_tongsinsa_ending", "title": "박문수 진엔딩: 한양 경조 평화 행렬"},
    "sc_nation_baekdu_halla": {"id": "vid_nat_baekdu_halla_ending", "title": "전우치 진엔딩: 백두~한라 지맥의 빛"},
    "ev_main_merchant": {"id": "vid_select_mandeok", "title": "김만덕 캐릭터 선택/오프닝"},
    "ev_main_eosa": {"id": "vid_select_parkmunsu", "title": "박문수 캐릭터 선택/오프닝"},
    "ev_main_dosa": {"id": "vid_select_jeonwoochi", "title": "전우치 캐릭터 선택/오프닝"},
}


def load_json(name: str):
    return json.loads((DATA / name).read_text(encoding="utf-8"))


def index_assets():
    portraits = {}
    if (ASSETS / "portraits").exists():
        for p in (ASSETS / "portraits").rglob("*.png"):
            portraits[p.stem] = "../assets/" + p.relative_to(ASSETS).as_posix()
    illusts = {}
    if (ASSETS / "illust").exists():
        for p in (ASSETS / "illust").glob("*.png"):
            illusts[p.stem] = "../assets/" + p.relative_to(ASSETS).as_posix()
    icons = {}
    if (ASSETS / "icons").exists():
        for p in (ASSETS / "icons").rglob("*.png"):
            icons[p.name] = "../assets/" + p.relative_to(ASSETS).as_posix()
    scenes = {}
    if (ASSETS / "scenes").exists():
        for p in (ASSETS / "scenes").rglob("*.png"):
            scenes[p.stem] = "../assets/" + p.relative_to(ASSETS).as_posix()
    videos = {}
    if (ASSETS / "video").exists():
        for p in (ASSETS / "video").rglob("*.mp4"):
            videos[p.stem] = "../assets/" + p.relative_to(ASSETS).as_posix()
    return {"portraits": portraits, "illusts": illusts, "icons": icons, "scenes": scenes, "videos": videos}


def build_dataset():
    ov = load_json("00_overview.json")
    reg_doc = load_json("regions.json")
    st_doc = load_json("24_story.json")
    ev_doc = load_json("20_events.json")
    cp_doc = load_json("13_companions.json")
    sp_doc = load_json("03_specialties.json")
    au_doc = load_json("28_audio.json")
    her_doc = load_json("01_heritage.json")
    eq_doc = load_json("02_equipment.json")
    mt_doc = load_json("05_materials.json")
    sk_doc = load_json("14_skills.json")
    bk_doc = load_json("15_recipe_books.json")

    idx = index_assets()
    regions = {str(r["id"]): str(r["name"]) for r in reg_doc.get("regions", [])}
    nodes = {}
    for n in reg_doc.get("nodes", []):
        nodes[str(n["id"])] = {"name": str(n["name"]), "region": str(n.get("region", "")), "type": str(n.get("type", ""))}

    items = {}
    for src, key in [
        (her_doc, "heritage"),
        (eq_doc, "items"),
        (mt_doc, "materials"),
        (sp_doc, "specialties"),
        (sp_doc, "specialty_recipes"),
        (bk_doc, "books"),
        (sk_doc, "skills"),
    ]:
        for row in src.get(key, []):
            rid = str(row.get("id", ""))
            ic = str(row.get("icon", ""))
            items[rid] = {
                "name": str(row.get("name", rid)),
                "icon": idx["icons"].get(ic, ""),
                "tier": row.get("tier", 1),
            }

    sfx_map = {}
    for k, v in au_doc.get("sfx", {}).items():
        p = str(v.get("path", "")).replace("res://assets/", "../assets/")
        sfx_map[k] = {"url": p, "notes": str(v.get("notes", k))}

    def resolve_portrait(who: str, emotion: str = "") -> str:
        base = str(who or "")
        expr = ""
        if "@" in base:
            base, expr = base.rsplit("@", 1)
        elif emotion in EMOTION_EXPR:
            expr = EMOTION_EXPR[emotion]
        if base == "hero":
            base = "hero_cls_eosa"
        elif base.startswith("npc:"):
            parts = base.split(":", 2)
            base = f"npc_{parts[1]}" if len(parts) >= 2 else "npc_traveler"
        elif base.startswith("enemy:"):
            base = base[6:]
        if expr and f"{base}_{expr}" in idx["portraits"]:
            return idx["portraits"][f"{base}_{expr}"]
        return idx["portraits"].get(base, idx["portraits"].get("hero_cls_eosa", ""))

    def resolve_sfx(raw: str) -> dict:
        if not raw:
            return {}
        key = raw if raw in sfx_map else SFX_ALIAS.get(raw, raw)
        entry = sfx_map.get(key, {})
        return {"raw": raw, "resolved": key, "url": entry.get("url", ""), "notes": entry.get("notes", raw)}

    def pack_lines(lines: list) -> list:
        out = []
        for i, ln in enumerate(lines or []):
            if not isinstance(ln, dict):
                continue
            rc = ln.get("reaction") if isinstance(ln.get("reaction"), dict) else {}
            il = ln.get("illust") if isinstance(ln.get("illust"), dict) else {}
            iid = str(il.get("illust_id", "")) if il.get("needed") else ""
            out.append({
                "idx": i,
                "who": str(ln.get("who", "")),
                "emotion": str(ln.get("emotion", "")),
                "portrait": resolve_portrait(str(ln.get("who", "")), str(ln.get("emotion", ""))),
                "text": str(ln.get("text", "")),
                "hero_variants": ln.get("hero_variants") if isinstance(ln.get("hero_variants"), dict) else None,
                "sfx": resolve_sfx(str(rc.get("sfx", ""))),
                "illust_sfx": resolve_sfx(str(rc.get("illust_sfx", ""))),
                "anim": str(rc.get("anim", "")),
                "illust_id": iid,
                "illust_url": idx["illusts"].get(iid, "") if iid else "",
                "illust_prompt": str(il.get("illust_prompt", "")) if il else "",
                "scene_desc": str(ln.get("scene_desc", "")),
            })
        return out

    narratives = st_doc.get("narratives", {})

    def pack_narrative(nid: str) -> list:
        nar = narratives.get(nid, {})
        if not isinstance(nar, dict) or not nar:
            return []
        blocks = []
        if isinstance(nar.get("intro"), dict):
            blocks.append({"key": "intro", "label": "도입 (Intro)", "lines": pack_lines(nar["intro"].get("lines", []))})
        for si, st in enumerate(nar.get("steps", []) or []):
            if isinstance(st, dict):
                blocks.append({"key": f"step:{si}", "label": f"경유 {si+1}단계", "lines": pack_lines(st.get("lines", []))})
        if isinstance(nar.get("outro"), dict):
            blocks.append({"key": "outro", "label": "완료 (Outro)", "lines": pack_lines(nar["outro"].get("lines", []))})
        for cat in ("minigame_dialogue", "battle_dialogue", "deliver_dialogue"):
            subd = nar.get(cat)
            if isinstance(subd, dict):
                for subk, subv in subd.items():
                    if isinstance(subv, dict) and subv.get("lines"):
                        blocks.append({"key": f"{cat}:{subk}", "label": f"{cat}.{subk}", "lines": pack_lines(subv["lines"])})
        return [b for b in blocks if b["lines"]]

    # 1. Quests (247)
    quests_out = []
    for q in st_doc.get("quests", []):
        qid = str(q["id"])
        av = q.get("avail", {})
        route = [str(x) for x in q.get("route", [])]
        reg = str(av.get("region", nodes.get(route[0], {}).get("region", "") if route else ""))
        nblocks = pack_narrative(qid)
        all_lines = [ln for b in nblocks for ln in b["lines"]]
        rw = q.get("reward", {})
        rw_items = []
        for rk in ("item", "fallback_item", "mount"):
            if rk in rw and str(rw[rk]) in items:
                it = items[str(rw[rk])]
                rw_items.append({"id": str(rw[rk]), "name": it["name"], "icon": it["icon"]})
        if "learn_skill" in rw and str(rw["learn_skill"]) in items:
            it = items[str(rw["learn_skill"])]
            rw_items.append({"id": str(rw["learn_skill"]), "name": "기예: " + it["name"], "icon": it["icon"]})
        quests_out.append({
            "id": qid,
            "name": str(q.get("name", qid)),
            "type": str(q.get("type", "")),
            "tier": int(q.get("tier", 1)),
            "min_rank": int(q.get("min_rank", 1)),
            "region": reg,
            "region_name": regions.get(reg, reg),
            "hero_bias": str(q.get("hero_bias", "")),
            "board_group": str(q.get("board_group", "")),
            "prereq": str(av.get("prereq_quest", "")),
            "rumor_required": bool(av.get("rumor_required", False)),
            "avail": av,
            "unlock_req": q.get("unlock_requirements", {}),
            "summary": str(q.get("summary", "")),
            "route": [{"id": r, "name": nodes.get(r, {}).get("name", items.get(r, {}).get("name", r))} for r in route],
            "reward": rw,
            "reward_items": rw_items,
            "blocks": nblocks,
            "has_illust": any(bool(ln["illust_id"]) for ln in all_lines),
            "has_sfx": any(bool(ln["sfx"] or ln["illust_sfx"]) for ln in all_lines),
            "has_variants": any(bool(ln["hero_variants"]) for ln in all_lines),
            "line_count": len(all_lines),
        })

    # 2. Main Scenarios (22)
    mains_out = []
    for m in ev_doc.get("main_scenarios", []):
        mid = str(m["id"])
        ch_blocks = []
        all_lines = []
        for ch in m.get("chapters", []):
            ch_no = ch.get("chapter", 1)
            for si, st in enumerate(ch.get("stages", [])):
                dlg = st.get("dialogue", {})
                lines = pack_lines(dlg.get("lines", [])) if isinstance(dlg, dict) else []
                if not lines and st.get("text"):
                    lines = pack_lines([{"who": st.get("who", "narration"), "text": st.get("text", "")}])
                if lines:
                    ch_blocks.append({
                        "key": f"ch{ch_no}_st{si}",
                        "label": f"{ch_no}장 · {nodes.get(str(st.get('node', '')), {}).get('name', st.get('node', ''))} ({st.get('action', '')})",
                        "lines": lines,
                    })
                    all_lines.extend(lines)
        vslot = FLOW_VIDEO_SLOTS.get(mid, {})
        mains_out.append({
            "id": mid,
            "name": str(m.get("name", mid)),
            "class_id": str(m.get("class", "")),
            "type": str(m.get("type", "main")),
            "chapters": len(m.get("chapters", [])),
            "video": {"id": vslot.get("id", ""), "title": vslot.get("title", ""), "url": idx["videos"].get(vslot.get("id", ""), "")},
            "blocks": ch_blocks,
            "has_illust": any(bool(ln["illust_id"]) for ln in all_lines),
            "has_sfx": any(bool(ln["sfx"] or ln["illust_sfx"]) for ln in all_lines),
            "has_variants": any(bool(ln["hero_variants"]) for ln in all_lines),
            "line_count": len(all_lines),
        })

    # 3. Events (64)
    events_out = []
    for ev in ev_doc.get("events", []):
        eid = str(ev["id"])
        tr = ev.get("trigger", {})
        reg = str(tr.get("region", nodes.get(str(tr.get("node", "")), {}).get("region", "")))
        blocks = []
        all_lines = []
        for si, st in enumerate(ev.get("stages", [])):
            dlg = st.get("dialogue", {})
            lines = pack_lines(dlg.get("lines", [])) if isinstance(dlg, dict) else []
            if not lines and st.get("text"):
                lines = pack_lines([{"who": st.get("who", "narration"), "text": st.get("text", "")}])
            if lines:
                blocks.append({
                    "key": f"stage:{si}",
                    "label": f"단계 {si+1} · {nodes.get(str(st.get('node', '')), {}).get('name', st.get('node', ''))}",
                    "lines": lines,
                })
                all_lines.extend(lines)
        events_out.append({
            "id": eid,
            "name": str(ev.get("name", eid)),
            "tier": int(ev.get("tier", 1)),
            "region": reg,
            "region_name": regions.get(reg, reg or "공통"),
            "trigger": tr,
            "blocks": blocks,
            "has_illust": any(bool(ln["illust_id"]) for ln in all_lines),
            "has_sfx": any(bool(ln["sfx"] or ln["illust_sfx"]) for ln in all_lines),
            "has_variants": any(bool(ln["hero_variants"]) for ln in all_lines),
            "line_count": len(all_lines),
        })

    # 4. Companions (77)
    comps_out = []
    for c in cp_doc.get("companions", []):
        cid = str(c["id"])
        bq = c.get("bond_quest", {})
        bq_id = str(bq.get("id", ""))
        blocks = pack_narrative(bq_id) if bq_id else []
        for pq in c.get("promotion", []):
            pqid = str(pq.get("id", ""))
            for b in pack_narrative(pqid):
                b["label"] = f"승급 Lv.{pq.get('tier', '')} ({b['label']})"
                blocks.append(b)
        all_lines = [ln for b in blocks for ln in b["lines"]]
        comps_out.append({
            "id": cid,
            "name": str(c.get("name", cid)),
            "portrait": idx["portraits"].get(cid, ""),
            "tier_range": f"{c.get('start_tier', 1)}~{c.get('max_tier', 5)}",
            "primary_k": str(c.get("primary_knowledge", "")),
            "signature_item": str(c.get("signature_item", "")),
            "awakened_skill": items.get(str(c.get("awakened_skill", "")), {}).get("name", str(c.get("awakened_skill", ""))),
            "bond_quest": {"id": bq_id, "name": str(bq.get("name", "")), "node": nodes.get(str(bq.get("trigger_node", "")), {}).get("name", "")},
            "blocks": blocks,
            "has_illust": any(bool(ln["illust_id"]) for ln in all_lines),
            "has_sfx": any(bool(ln["sfx"] or ln["illust_sfx"]) for ln in all_lines),
            "line_count": len(all_lines),
        })

    # 5. Trade quests (20)
    trades_out = []
    for tq in sp_doc.get("trade_quests", []):
        iid = str(tq.get("item", ""))
        it = items.get(iid, {"name": iid, "icon": ""})
        fn = str(tq.get("from", ""))
        tn = str(tq.get("to", ""))
        trades_out.append({
            "id": str(tq["id"]),
            "name": str(tq.get("name", tq["id"])),
            "tier": int(tq.get("tier", 1)),
            "item_name": it["name"],
            "item_icon": it["icon"],
            "qty": int(tq.get("qty", 1)),
            "from_name": nodes.get(fn, {}).get("name", fn),
            "to_name": nodes.get(tn, {}).get("name", tn),
            "margin": float(tq.get("margin", 1.8)),
            "repeat": bool(tq.get("repeat", False)),
            "consign": bool(tq.get("consign", False)),
        })

    # 6. P1 Art Comparisons
    p1_pairs = [
        ("hero_mandeok", "김만덕 (상인 · 주인공)", "../assets/portraits/hero_mandeok.png", "../assets/concept/p1_candidates/p1_hero_mandeok.png"),
        ("hero_eosa", "박문수 (암행어사 · 주인공)", "../assets/portraits/hero_cls_eosa.png", "../assets/concept/p1_candidates/p1_hero_eosa.png"),
        ("hero_dosa", "전우치 (도사 · 주인공)", "../assets/portraits/hero_cls_dosa.png", "../assets/concept/p1_candidates/p1_hero_dosa.png"),
        ("ref_intro_map_desk", "오프닝 컷1: 대동여지도 책상 (Flow Ingredients)", "../assets/scenes/title_bg.png", "../assets/concept/p1_candidates/p1_ref_intro_map_desk.png"),
        ("ref_intro_baekdu_landscape", "오프닝 컷2: 백두대간 일출 전경 (Flow Ingredients)", "../assets/parallax/map_16/far.png", "../assets/concept/p1_candidates/p1_ref_intro_baekdu_landscape.png"),
        ("ref_intro_three_heroes", "오프닝 컷3: 삼인 출정 뒷모습 (Flow Ingredients)", "../assets/scenes/title_bg.png", "../assets/concept/p1_candidates/p1_ref_intro_three_heroes.png"),
    ]
    art_out = []
    for aid, title, old_rel, new_rel in p1_pairs:
        new_exists = (DOCS / new_rel).resolve().exists()
        art_out.append({"id": aid, "title": title, "old_url": old_rel, "new_url": new_rel if new_exists else "", "ready": new_exists})

    return {
        "regions": regions,
        "sfx_list": sorted(sfx_map.keys()),
        "quests": quests_out,
        "mains": mains_out,
        "events": events_out,
        "companions": comps_out,
        "trades": trades_out,
        "art": art_out,
    }


HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="ko">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>대동여지도 퀘스트 · 미디어 통합 점검/편집기</title>
<style>
  :root { --bg:#f6f1e4; --card:#fffcf4; --ink:#2b1f14; --muted:#6e5a46; --line:#d8ccb4; --acc:#9f3d1e; --acc2:#245a73; --gold:#b8860b; }
  * { box-sizing: border-box; }
  body { margin:0; font-family:'Malgun Gothic','Apple SD Gothic Neo',sans-serif; background:var(--bg); color:var(--ink); display:flex; flex-direction:column; height:100vh; }
  header { background:#2a1d13; color:#f7edd9; padding:10px 16px; display:flex; align-items:center; gap:12px; flex-wrap:wrap; border-bottom:3px solid var(--gold); }
  header h1 { margin:0; font-size:18px; letter-spacing:-0.3px; }
  .tabs { display:flex; gap:6px; flex-wrap:wrap; }
  .tab { background:#3f2e20; color:#e6d8be; border:1px solid #634932; border-radius:6px; padding:6px 12px; cursor:pointer; font-size:13px; }
  .tab.active { background:#b8860b; color:#1f140a; font-weight:700; border-color:#ffd76a; }
  .toolbar { background:#ede3ce; padding:8px 16px; display:flex; gap:8px; flex-wrap:wrap; align-items:center; border-bottom:1px solid var(--line); }
  .toolbar input, .toolbar select { padding:6px 9px; border:1px solid #bda989; border-radius:5px; background:#fff; font-size:13px; }
  .chip { display:inline-flex; align-items:center; gap:4px; background:#fffaf0; border:1px solid #cbb796; border-radius:16px; padding:4px 10px; font-size:12px; cursor:pointer; user-select:none; }
  .chip input { margin:0; }
  .btn { padding:6px 12px; border-radius:6px; border:1px solid #8a6c48; background:#fff; cursor:pointer; font-size:12px; font-weight:600; }
  .btn.primary { background:var(--acc); color:#fff; border-color:#742610; }
  .btn.blue { background:var(--acc2); color:#fff; border-color:#183e50; }
  .main { flex:1; display:grid; grid-template-columns: 44% 56%; min-height:0; }
  .left { border-right:2px solid var(--line); overflow:auto; background:var(--card); }
  .right { overflow:auto; padding:16px; background:#faf5ea; }
  table { width:100%; border-collapse:collapse; font-size:12.5px; }
  thead th { position:sticky; top:0; background:#e7dac0; text-align:left; padding:8px 8px; border-bottom:2px solid #c2ae89; z-index:2; }
  tbody tr { border-bottom:1px solid #eee5d2; cursor:pointer; }
  tbody tr:hover { background:#f5ebd6; }
  tbody tr.sel { background:#fde7bd; font-weight:600; }
  td { padding:7px 8px; vertical-align:top; }
  .badge { display:inline-block; padding:1px 6px; border-radius:4px; font-size:11px; margin-right:3px; border:1px solid transparent; }
  .b-rec { background:#fff3cd; border-color:#e0b646; color:#6c4700; }
  .b-ill { background:#e3f2fd; border-color:#64b5f6; color:#0d47a1; }
  .b-sfx { background:#e8f5e9; border-color:#81c784; color:#1b5e20; }
  .b-var { background:#f3e5f5; border-color:#ba68c8; color:#4a148c; }
  .b-pre { background:#fbe9e7; border-color:#ff8a65; color:#bf360c; }
  .b-edit { background:#ffecb3; border-color:#ffa000; color:#8d4e00; }
  .panel { background:#fff; border:1px solid var(--line); border-radius:8px; padding:12px 14px; margin-bottom:12px; box-shadow:0 1px 3px rgba(0,0,0,0.04); }
  .route-bar { display:flex; gap:6px; flex-wrap:wrap; align-items:center; margin-top:6px; }
  .node-pill { background:#f2ead8; border:1px solid #cbb996; border-radius:14px; padding:3px 10px; font-size:12px; }
  .rw-chip { display:inline-flex; align-items:center; gap:5px; background:#f8f4e8; border:1px solid #d7c7a7; border-radius:6px; padding:3px 8px; margin-right:6px; font-size:12px; }
  .rw-chip img { width:22px; height:22px; object-fit:contain; }
  .line-card { display:grid; grid-template-columns:64px 1fr; gap:10px; padding:10px; border:1px solid #e4d8c0; border-radius:8px; margin-top:8px; background:#fffefb; }
  .portrait { width:64px; height:80px; object-fit:cover; border-radius:6px; border:1px solid #bfa882; background:#eee; }
  .illust-thumb { max-width:340px; border-radius:6px; border:2px solid #b59970; cursor:zoom-in; margin-top:6px; display:block; }
  .sfx-btn { background:#eef7f1; border:1px solid #75b789; border-radius:14px; padding:2px 9px; font-size:11.5px; cursor:pointer; color:#1b5e20; margin-right:5px; }
  .var-box { margin-top:6px; background:#f9f4fc; border:1px solid #dfc8eb; border-radius:6px; padding:6px 8px; font-size:12px; }
  .var-row { margin-top:3px; }
  .art-grid { display:grid; grid-template-columns:1fr 1fr; gap:14px; padding:16px; }
  .art-card { background:#fff; border:1px solid var(--line); border-radius:10px; padding:12px; }
  .art-cols { display:grid; grid-template-columns:1fr 1fr; gap:10px; margin-top:8px; }
  .art-cols img { width:100%; max-height:360px; object-fit:contain; background:#f3ede0; border-radius:6px; border:1px solid #cab896; cursor:zoom-in; }
  #lightbox { position:fixed; inset:0; background:rgba(15,10,6,0.86); display:none; align-items:center; justify-content:center; z-index:99; flex-direction:column; gap:10px; }
  #lightbox img { max-width:92vw; max-height:86vh; border-radius:8px; border:2px solid #e0c693; }
  .edit-box { margin-top:6px; background:#fff8e8; border:1px solid #e3b963; padding:8px; border-radius:6px; }
  .edit-box textarea, .edit-box input, .edit-box select { width:100%; margin-top:4px; padding:5px; font-size:12.5px; border:1px solid #ccb68c; border-radius:4px; font-family:inherit; }
</style>
</head>
<body>
<header>
  <h1>🗺️ 대동여지도 퀘스트 · 시나리오 · 미디어 점검기</h1>
  <div class="tabs" id="tabs"></div>
  <div style="margin-left:auto;display:flex;gap:8px;align-items:center;">
    <span id="editCount" style="font-size:12px;color:#ffd87c;">수정 0건</span>
    <button class="btn blue" onclick="exportEdits()">💾 수정본 JSON 내보내기</button>
    <button class="btn primary" onclick="saveToServer()">⚡ 서버 저장 (--serve)</button>
  </div>
</header>
<div class="toolbar" id="toolbar">
  <input id="qSearch" type="search" placeholder="ID · 제목 · 대사 · 노드 · NPC 검색..." style="min-width:250px;" oninput="renderList()" />
  <select id="fRegion" onchange="renderList()"><option value="">전체 권역</option></select>
  <select id="fType" onchange="renderList()"><option value="">전체 유형</option></select>
  <select id="fBias" onchange="renderList()">
    <option value="">전체 성향</option>
    <option value="cls_merchant">김만덕 추천</option>
    <option value="cls_eosa">박문수 추천</option>
    <option value="cls_dosa">전우치 추천</option>
  </select>
  <label class="chip"><input type="checkbox" id="cIll" onchange="renderList()" /> 일러스트</label>
  <label class="chip"><input type="checkbox" id="cSfx" onchange="renderList()" /> 효과음</label>
  <label class="chip"><input type="checkbox" id="cVar" onchange="renderList()" /> 3인 어조</label>
  <label class="chip"><input type="checkbox" id="cPre" onchange="renderList()" /> 연계/소문</label>
  <label class="chip"><input type="checkbox" id="cEd" onchange="renderList()" /> 수정됨</label>
  <span id="statLbl" style="margin-left:auto;font-size:12px;color:var(--muted);"></span>
</div>
<div class="main" id="splitView">
  <div class="left" id="listWrap"></div>
  <div class="right" id="detailWrap"></div>
</div>
<div id="artWrap" style="display:none;overflow:auto;flex:1;"></div>
<div id="lightbox" onclick="this.style.display='none'">
  <img id="lbImg" src="" />
  <div id="lbCap" style="color:#f6ebd2;font-size:13px;"></div>
</div>
<audio id="sfxPlayer"></audio>

<script>
const DATA = __DATA_JSON__;
const LS_KEY = "daedong_inspector_edits_v1";
let EDITS = JSON.parse(localStorage.getItem(LS_KEY) || '{"quests":{},"narratives":{}}');
let TAB = "quests";
let SEL_ID = null;

function esc(s){ return String(s||"").replace(/[&<>"']/g, m=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[m])); }
function escJs(s){ return esc(String(s||"").replace(/\\/g,"\\\\").replace(/'/g,"\\'").replace(/\r/g,"\\r").replace(/\n/g,"\\n")); }
function countEdits(){
  let n = Object.keys(EDITS.quests||{}).length;
  for(const nid in (EDITS.narratives||{})){
    for(const sec in EDITS.narratives[nid]) n += Object.keys(EDITS.narratives[nid][sec]).length;
  }
  document.getElementById("editCount").textContent = "수정 " + n + "건";
  localStorage.setItem(LS_KEY, JSON.stringify(EDITS));
}
function playSfx(url){
  if(!url){ alert("아직 연결된 .ogg 파일이 없습니다."); return; }
  const a = document.getElementById("sfxPlayer");
  a.src = url; a.play().catch(()=>alert("로컬 파일 재생은 `python tools/quest_inspector.py --serve` 로 여시면 원활합니다."));
}
function zoomImg(url, cap){
  document.getElementById("lbImg").src = url;
  document.getElementById("lbCap").textContent = cap || "";
  document.getElementById("lightbox").style.display = "flex";
}

function init(){
  const tabsEl = document.getElementById("tabs");
  const defs = [
    ["quests", `퀘스트 (${DATA.quests.length})`],
    ["mains", `메인 시나리오 (${DATA.mains.length})`],
    ["events", `이벤트 (${DATA.events.length})`],
    ["companions", `동료·인연 (${DATA.companions.length})`],
    ["trades", `무역 의뢰 (${DATA.trades.length})`],
    ["art", `1순위 아트 비교 (${DATA.art.length})`],
  ];
  tabsEl.innerHTML = defs.map(([k,l])=>`<button class="tab ${k===TAB?'active':''}" onclick="switchTab('${k}')">${l}</button>`).join("");
  const fReg = document.getElementById("fRegion");
  Object.entries(DATA.regions).forEach(([k,v])=>fReg.insertAdjacentHTML("beforeend", `<option value="${esc(k)}">${esc(v)}</option>`));
  const fType = document.getElementById("fType");
  const types = [...new Set(DATA.quests.map(q=>q.type))].sort();
  types.forEach(t=>fType.insertAdjacentHTML("beforeend", `<option value="${esc(t)}">${esc(t)}</option>`));
  countEdits();
  renderList();
}

function switchTab(k){
  TAB = k; SEL_ID = null;
  document.querySelectorAll(".tab").forEach((el,i)=>el.classList.toggle("active", ["quests","mains","events","companions","trades","art"][i]===k));
  const isArt = (k === "art");
  document.getElementById("toolbar").style.display = isArt ? "none" : "flex";
  document.getElementById("splitView").style.display = isArt ? "none" : "grid";
  document.getElementById("artWrap").style.display = isArt ? "block" : "none";
  if(isArt) renderArt(); else renderList();
}

function effectiveText(nid, sec, idx, orig){
  return (((EDITS.narratives||{})[nid]||{})[sec]||{})[idx]?.text ?? orig;
}
function isEditedItem(item){
  if(EDITS.quests && EDITS.quests[item.id]) return true;
  if(EDITS.narratives && EDITS.narratives[item.id]) return true;
  return false;
}

function filteredRows(){
  const q = document.getElementById("qSearch").value.trim().toLowerCase();
  const reg = document.getElementById("fRegion").value;
  const tp = document.getElementById("fType").value;
  const bias = document.getElementById("fBias").value;
  const ill = document.getElementById("cIll").checked;
  const sfx = document.getElementById("cSfx").checked;
  const vr = document.getElementById("cVar").checked;
  const pre = document.getElementById("cPre").checked;
  const ed = document.getElementById("cEd").checked;
  let arr = DATA[TAB] || [];
  return arr.filter(x=>{
    if(reg && (x.region||"") !== reg) return false;
    if(tp && (x.type||"") !== tp) return false;
    if(bias && (x.hero_bias||"") !== bias) return false;
    if(ill && !x.has_illust) return false;
    if(sfx && !x.has_sfx) return false;
    if(vr && !x.has_variants) return false;
    if(pre && !(x.prereq || x.rumor_required)) return false;
    if(ed && !isEditedItem(x)) return false;
    if(q){
      const hay = JSON.stringify(x).toLowerCase();
      if(!hay.includes(q)) return false;
    }
    return true;
  });
}

function renderList(){
  const rows = filteredRows();
  document.getElementById("statLbl").textContent = `${rows.length}건 표시`;
  if(TAB === "trades"){
    document.getElementById("listWrap").innerHTML = `<table><thead><tr><th>유형</th><th>특산물</th><th>출발 → 도착</th><th>배율</th></tr></thead><tbody>` +
      rows.map(r=>`<tr class="${r.id===SEL_ID?'sel':''}" onclick="selectRow('${esc(r.id)}')">
        <td>T${r.tier} ${r.consign?'위탁':'매매'}</td>
        <td><img src="${esc(r.item_icon)}" style="width:20px;height:20px;vertical-align:middle;" onerror="this.style.display='none'"/> ${esc(r.item_name)} ×${r.qty}</td>
        <td>${esc(r.from_name)} → ${esc(r.to_name)}</td><td>×${r.margin}</td></tr>`).join("") + `</tbody></table>`;
    if(!SEL_ID && rows.length) selectRow(rows[0].id);
    return;
  }
  document.getElementById("listWrap").innerHTML = `<table><thead><tr><th>ID / 권역</th><th>제목 · 특징</th><th>등급/대사</th></tr></thead><tbody>` +
    rows.map(r=>{
      const qname = (EDITS.quests[r.id]?.name) ?? r.name;
      const badges = [
        r.hero_bias === "cls_merchant" ? '<span class="badge b-rec">김만덕</span>' : (r.hero_bias==="cls_eosa"?'<span class="badge b-rec">박문수</span>':(r.hero_bias==="cls_dosa"?'<span class="badge b-rec">전우치</span>':'')),
        r.has_illust ? '<span class="badge b-ill">그림</span>' : '',
        r.has_sfx ? '<span class="badge b-sfx">소리</span>' : '',
        r.has_variants ? '<span class="badge b-var">3인어조</span>' : '',
        r.prereq ? '<span class="badge b-pre">연계</span>' : '',
        isEditedItem(r) ? '<span class="badge b-edit">수정</span>' : '',
      ].join("");
      return `<tr class="${r.id===SEL_ID?'sel':''}" onclick="selectRow('${esc(r.id)}')">
        <td><div style="font-size:11px;color:var(--muted)">${esc(r.id)}</div><div>${esc(r.region_name || r.class_id || '')}</div></td>
        <td><div>${esc(qname)}</div><div style="margin-top:3px;">${badges}</div></td>
        <td>${r.tier ? 'T'+r.tier+' / R'+(r.min_rank||1) : ''}<div>${r.line_count||0}줄</div></td>
      </tr>`;
    }).join("") + `</tbody></table>`;
  if(!SEL_ID && rows.length) selectRow(rows[0].id);
  else if(rows.length && !rows.some(x=>x.id===SEL_ID)) selectRow(rows[0].id);
}

function selectRow(id){
  SEL_ID = id;
  document.querySelectorAll("#listWrap tbody tr").forEach(tr=>{
    const oc = tr.getAttribute("onclick") || "";
    tr.classList.toggle("sel", oc.includes("'"+id+"'"));
  });
  const item = (DATA[TAB]||[]).find(x=>x.id===id);
  const el = document.getElementById("detailWrap");
  if(!item){ el.innerHTML = ""; return; }
  if(TAB === "trades"){
    el.innerHTML = `<div class="panel"><h2>${esc(item.name)} (${esc(item.id)})</h2>
      <p><img src="${esc(item.item_icon)}" style="width:36px;height:36px;vertical-align:middle;" onerror="this.style.display='none'"/> <b>${esc(item.item_name)} ×${item.qty}</b></p>
      <p>경로: <b>${esc(item.from_name)}</b> → <b>${esc(item.to_name)}</b> · 대금 배율 ×${item.margin} · ${item.repeat?'5일장 반복':'1회'} · ${item.consign?'화주 위탁':'직접 매입'}</p></div>`;
    return;
  }
  const qPatch = EDITS.quests[item.id] || {};
  const dispName = qPatch.name ?? item.name;
  const dispSum = qPatch.summary ?? (item.summary || "");
  let html = `<div class="panel">
    <div style="display:flex;justify-content:space-between;align-items:start;gap:8px;">
      <div>
        <div style="font-size:12px;color:var(--muted);">${esc(item.id)} · ${esc(item.type||'')} ${item.board_group?'· 게시판:'+esc(item.board_group):''}</div>
        <h2 style="margin:4px 0;">${esc(dispName)}</h2>
      </div>
      ${TAB==='quests' ? `<button class="btn" onclick="toggleQuestEdit('${esc(item.id)}')">✏ 제목·요약 수정</button>` : ''}
    </div>
    ${item.portrait ? `<img src="${esc(item.portrait)}" style="width:76px;height:95px;object-fit:cover;border-radius:6px;float:right;margin-left:10px;border:1px solid #b8a37e;">` : ''}
    ${dispSum ? `<p style="margin:6px 0;color:#4a3929;">${esc(dispSum)}</p>` : ''}
    ${item.prereq ? `<p style="font-size:12px;color:#b23b1c;">🔗 선행 퀘스트 필요: <b>${esc(item.prereq)}</b></p>` : ''}
    ${item.rumor_required ? `<p style="font-size:12px;color:#7a4e00;">🗣️ 주막·탐색 소문 해금 필요</p>` : ''}
    ${item.video && item.video.id ? `<p style="font-size:12px;background:#eef5fa;padding:6px 8px;border-radius:6px;border:1px solid #a8cadf;">🎬 Google Flow 영상 슬롯: <b>${esc(item.video.id)}</b> — ${esc(item.video.title)} ${item.video.url?`<a href="${esc(item.video.url)}" target="_blank">[재생]</a>`:'(미제작 · 가이드 §3~4 참조)'}</p>` : ''}
    ${item.route ? `<div class="route-bar"><b>동선:</b> ${item.route.map(n=>`<span class="node-pill">${esc(n.name)}</span>`).join(" → ")}</div>` : ''}
    ${item.reward_items && item.reward_items.length ? `<div style="margin-top:8px;"><b>주요 보상:</b> ${item.reward_items.map(ri=>`<span class="rw-chip">${ri.icon?`<img src="${esc(ri.icon)}">`:''}${esc(ri.name)}</span>`).join("")}</div>` : ''}
    <div id="qEditMount"></div>
  </div>`;

  for(const blk of (item.blocks || [])){
    html += `<div class="panel"><h3 style="margin:0 0 8px 0;font-size:14px;color:var(--acc);">${esc(blk.label)} (${blk.lines.length}줄)</h3>`;
    for(const ln of blk.lines){
      const lp = (((EDITS.narratives||{})[item.id]||{})[blk.key]||{})[ln.idx] || {};
      const txt = lp.text ?? ln.text;
      const emo = lp.emotion ?? ln.emotion;
      const hv = lp.hero_variants ?? ln.hero_variants;
      const sfxRaw = lp.sfx !== undefined ? lp.sfx : (ln.sfx?.raw || "");
      const isfxRaw = lp.illust_sfx !== undefined ? lp.illust_sfx : (ln.illust_sfx?.raw || "");
      const sfxUrl = ln.sfx?.url || "";
      const isfxUrl = ln.illust_sfx?.url || "";
      html += `<div class="line-card">
        <img class="portrait" src="${esc(ln.portrait)}" onerror="this.style.opacity=0.2" />
        <div>
          <div style="display:flex;justify-content:space-between;align-items:center;gap:6px;flex-wrap:wrap;">
            <span><b>${esc(ln.who)}</b> ${emo?`<span class="badge b-var">@${esc(emo)}</span>`:''}</span>
            <span>
              ${sfxRaw ? `<button class="sfx-btn" onclick="playSfx('${esc(sfxUrl)}')">🔊 ${esc(sfxRaw)}</button>`:''}
              ${isfxRaw ? `<button class="sfx-btn" onclick="playSfx('${esc(isfxUrl)}')">✨ ${esc(isfxRaw)}</button>`:''}
              ${TAB==='quests' ? `<button class="btn" style="padding:2px 7px;font-size:11px;" onclick="toggleLineEdit('${esc(item.id)}','${esc(blk.key)}',${ln.idx})">✏ 대사 수정</button>`:''}
            </span>
          </div>
          <div style="margin-top:4px;line-height:1.5;">${esc(txt)}</div>
          ${hv ? `<div class="var-box"><b>🎭 주인공별 3인 어조</b>
            <div class="var-row"><b>[김만덕]</b> ${esc(hv.merchant||'')}</div>
            <div class="var-row"><b>[박문수]</b> ${esc(hv.eosa||'')}</div>
            <div class="var-row"><b>[전우치]</b> ${esc(hv.dosa||'')}</div>
          </div>`:''}
          ${ln.illust_id ? `<div style="margin-top:6px;">
            <span class="badge b-ill">🖼️ ${esc(ln.illust_id)}</span> ${ln.scene_desc?`<span style="font-size:11.5px;color:var(--muted)">${esc(ln.scene_desc)}</span>`:''}
            ${ln.illust_url ? `<img class="illust-thumb" src="${esc(ln.illust_url)}" onclick="zoomImg('${esc(ln.illust_url)}','${esc(ln.illust_id)}')" />` : `<div style="font-size:11px;color:#a33;">이미지 미생성 (${esc(ln.illust_id)})</div>`}
          </div>`:''}
          <div id="le_${esc(item.id)}_${esc(blk.key)}_${ln.idx}"></div>
        </div>
      </div>`;
    }
    html += `</div>`;
  }
  el.innerHTML = html;
}

function toggleQuestEdit(qid){
  const q = DATA.quests.find(x=>x.id===qid);
  const cur = EDITS.quests[qid] || {};
  document.getElementById("qEditMount").innerHTML = `<div class="edit-box">
    <label>제목:<input id="qe_name" value="${esc(cur.name ?? q.name)}"></label>
    <label>요약:<textarea id="qe_sum" rows="2">${esc(cur.summary ?? q.summary ?? '')}</textarea></label>
    <div style="margin-top:6px;display:flex;gap:6px;">
      <button class="btn primary" onclick="saveQuestEdit('${esc(qid)}')">적용</button>
      <button class="btn" onclick="document.getElementById('qEditMount').innerHTML=''">취소</button>
    </div></div>`;
}
function saveQuestEdit(qid){
  EDITS.quests[qid] = { name: document.getElementById("qe_name").value, summary: document.getElementById("qe_sum").value };
  countEdits(); renderList(); selectRow(qid);
}

function toggleLineEdit(qid, sec, idx){
  const q = DATA.quests.find(x=>x.id===qid);
  const blk = (q.blocks||[]).find(b=>b.key===sec);
  const ln = blk.lines.find(l=>l.idx===idx);
  const cur = (((EDITS.narratives||{})[qid]||{})[sec]||{})[idx] || {};
  const hv = cur.hero_variants ?? ln.hero_variants ?? {};
  const mnt = document.getElementById(`le_${qid}_${sec}_${idx}`);
  mnt.innerHTML = `<div class="edit-box">
    <label>기본 대사:<textarea id="let_txt" rows="2">${esc(cur.text ?? ln.text)}</textarea></label>
    <label>표정 (neutral/warm/serious/determined/surprised/humorous/sad/angry):<input id="let_emo" value="${esc(cur.emotion ?? ln.emotion)}"></label>
    <label>김만덕 어조:<input id="let_mer" value="${esc(hv.merchant ?? '')}"></label>
    <label>박문수 어조:<input id="let_eo" value="${esc(hv.eosa ?? '')}"></label>
    <label>전우치 어조:<input id="let_do" value="${esc(hv.dosa ?? '')}"></label>
    <label>대사 효과음 / 일러스트 효과음:<div style="display:grid;grid-template-columns:1fr 1fr;gap:6px;">
      <input id="let_sfx" placeholder="reaction.sfx" value="${esc(cur.sfx ?? ln.sfx?.raw ?? '')}">
      <input id="let_isfx" placeholder="reaction.illust_sfx" value="${esc(cur.illust_sfx ?? ln.illust_sfx?.raw ?? '')}">
    </div></label>
    <div style="margin-top:6px;display:flex;gap:6px;">
      <button class="btn primary" onclick="saveLineEdit('${esc(qid)}','${esc(sec)}',${idx})">적용</button>
      <button class="btn" onclick="selectRow('${esc(qid)}')">취소</button>
    </div></div>`;
}
function saveLineEdit(qid, sec, idx){
  EDITS.narratives[qid] = EDITS.narratives[qid] || {};
  EDITS.narratives[qid][sec] = EDITS.narratives[qid][sec] || {};
  const p = {
    text: document.getElementById("let_txt").value,
    emotion: document.getElementById("let_emo").value.trim(),
    sfx: document.getElementById("let_sfx").value.trim(),
    illust_sfx: document.getElementById("let_isfx").value.trim(),
  };
  const m = document.getElementById("let_mer").value.trim();
  const e = document.getElementById("let_eo").value.trim();
  const d = document.getElementById("let_do").value.trim();
  if(m || e || d) p.hero_variants = {merchant: m, eosa: e, dosa: d};
  EDITS.narratives[qid][sec][idx] = p;
  countEdits(); renderList(); selectRow(qid);
}

function renderArt(){
  document.getElementById("artWrap").innerHTML = `<div class="art-grid">` + DATA.art.map(a=>`
    <div class="art-card">
      <h3 style="margin:0;">${esc(a.title)}</h3>
      <div class="art-cols">
        <div>
          <div style="font-size:12px;font-weight:700;color:var(--muted);margin-bottom:4px;">기존 ComfyUI</div>
          <img src="${esc(a.old_url)}" onclick="zoomImg('${escJs(a.old_url)}','기존 ComfyUI: ${escJs(a.title)}')" />
        </div>
        <div>
          <div style="font-size:12px;font-weight:700;color:var(--acc);margin-bottom:4px;">신규 1순위 (${a.ready?'준비됨':'대기'})</div>
          ${a.ready ? `<img src="${esc(a.new_url)}" onclick="zoomImg('${escJs(a.new_url)}','신규 1순위: ${escJs(a.title)}')" />` : '<div style="padding:40px;text-align:center;color:#999;">미생성</div>'}
        </div>
      </div>
    </div>`).join("") + `</div>`;
}

function exportEdits(){
  const blob = new Blob([JSON.stringify(EDITS, null, 2)], {type:"application/json"});
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = "inspector_edits.json";
  a.click();
}
async function saveToServer(){
  try{
    const tok = window.__INSPECTOR_TOKEN__ || "";
    const r = await fetch("/api/save", {method:"POST", headers:{"Content-Type":"application/json","X-Inspector-Token":tok}, body:JSON.stringify(EDITS)});
    if(!r.ok) throw new Error("HTTP " + r.status);
    const d = await r.json();
    alert("저장 완료! 반영된 수정: " + d.applied + "건 (" + d.path + ")");
  }catch(e){
    alert("로컬 서버(--serve) 연결이 필요합니다. `💾 수정본 JSON 내보내기`로 저장하신 뒤 data_src/story/inspector_edits.json 에 두고 `--apply` 를 실행하셔도 됩니다.");
  }
}

init();
</script>
</body>
</html>
"""


def build_html() -> None:
    ds = build_dataset()
    DOCS.mkdir(parents=True, exist_ok=True)
    safe_json = json.dumps(ds, ensure_ascii=False).replace("</", "<\\/").replace("<!--", "<\\!--")
    html = HTML_TEMPLATE.replace("__DATA_JSON__", safe_json)
    OUT_HTML.write_text(html, encoding="utf-8")
    print(f"quest_inspector built: {OUT_HTML} (quests={len(ds['quests'])}, mains={len(ds['mains'])}, events={len(ds['events'])}, comps={len(ds['companions'])}, trades={len(ds['trades'])}, art={len(ds['art'])})")


def _apply_inspector_edits() -> int:
    if not EDITS_PATH.exists():
        return 0
    edits = json.loads(EDITS_PATH.read_text(encoding="utf-8"))
    n_applied = 0
    story_path = DATA / "24_story.json"
    st = json.loads(story_path.read_text(encoding="utf-8"))
    qmap = {str(q["id"]): q for q in st.get("quests", [])}
    nmap = st.get("narratives", {})
    for qid, patch in edits.get("quests", {}).items():
        if qid in qmap:
            for k in ("name", "summary"):
                if k in patch:
                    qmap[qid][k] = patch[k]
                    n_applied += 1
    for nid, secs in edits.get("narratives", {}).items():
        if nid not in nmap:
            continue
        nar = nmap[nid]
        for skey, lpatches in secs.items():
            target_lines = None
            if skey in ("intro", "outro") and isinstance(nar.get(skey), dict):
                target_lines = nar[skey].get("lines")
            elif skey.startswith("step:") and isinstance(nar.get("steps"), list):
                idx = int(skey.split(":")[1])
                if 0 <= idx < len(nar["steps"]) and isinstance(nar["steps"][idx], dict):
                    target_lines = nar["steps"][idx].get("lines")
            elif ":" in skey:
                cat, sub = skey.split(":", 1)
                if isinstance(nar.get(cat), dict) and isinstance(nar[cat].get(sub), dict):
                    target_lines = nar[cat][sub].get("lines")
            if not isinstance(target_lines, list):
                continue
            for lidx_s, lp in lpatches.items():
                lidx = int(lidx_s)
                if 0 <= lidx < len(target_lines) and isinstance(target_lines[lidx], dict):
                    ln = target_lines[lidx]
                    for f in ("text", "emotion", "hero_variants"):
                        if f in lp:
                            ln[f] = lp[f]
                    if "sfx" in lp or "illust_sfx" in lp:
                        rc = ln.setdefault("reaction", {})
                        if "sfx" in lp:
                            if lp["sfx"]:
                                rc["sfx"] = lp["sfx"]
                            else:
                                rc.pop("sfx", None)
                        if "illust_sfx" in lp:
                            if lp["illust_sfx"]:
                                rc["illust_sfx"] = lp["illust_sfx"]
                            else:
                                rc.pop("illust_sfx", None)
                    n_applied += 1
    if n_applied:
        story_path.write_text(json.dumps(st, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    return n_applied


def apply_edits() -> int:
    if not EDITS_PATH.exists():
        print(f"No edits file at {EDITS_PATH}")
        return 0
    n = _apply_inspector_edits()
    build_html()
    print(f"Applied {n} edit fields.")
    return n


def serve(port: int) -> None:
    build_html()
    session_token = secrets.token_urlsafe(24)
    allowed_prefixes = ("/docs/quest_inspector.html", "/assets/")

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, directory=str(ROOT), **kwargs)

        def do_GET(self):
            clean_path = self.path.split("?", 1)[0]
            if clean_path == "/docs/quest_inspector.html":
                raw_html = OUT_HTML.read_text(encoding="utf-8")
                injected = raw_html.replace("<script>", f"<script>window.__INSPECTOR_TOKEN__={json.dumps(session_token)};", 1).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Content-Length", str(len(injected)))
                self.end_headers()
                self.wfile.write(injected)
                return
            if not any(clean_path.startswith(p) for p in allowed_prefixes) or ".." in clean_path:
                self.send_response(403)
                self.end_headers()
                return
            super().do_GET()

        def do_POST(self):
            if self.path == "/api/save":
                origin = self.headers.get("Origin", "")
                if origin and not (origin.startswith(f"http://127.0.0.1:{port}") or origin.startswith(f"http://localhost:{port}")):
                    self.send_response(403)
                    self.end_headers()
                    return
                if self.headers.get("X-Inspector-Token", "") != session_token:
                    self.send_response(403)
                    self.end_headers()
                    return
                try:
                    length = int(self.headers.get("Content-Length", 0))
                except ValueError:
                    length = -1
                if length <= 0 or length > 10_000_000:
                    self.send_response(413)
                    self.end_headers()
                    return
                raw = self.rfile.read(length)
                data = json.loads(raw.decode("utf-8"))
                EDITS_PATH.parent.mkdir(parents=True, exist_ok=True)
                EDITS_PATH.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
                applied = apply_edits()
                resp = json.dumps({"ok": True, "applied": applied, "path": str(EDITS_PATH)}).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "application/json; charset=utf-8")
                self.send_header("Content-Length", str(len(resp)))
                self.end_headers()
                self.wfile.write(resp)
            else:
                self.send_response(404)
                self.end_headers()

    httpd = http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"Quest Inspector serving at http://127.0.0.1:{port}/docs/quest_inspector.html (Ctrl+C to stop)")
    httpd.serve_forever()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", action="store_true", help="docs/quest_inspector.html 생성")
    ap.add_argument("--apply", action="store_true", help="inspector_edits.json 반영")
    ap.add_argument("--serve", action="store_true", help="로컬 웹 서버 실행")
    ap.add_argument("--port", type=int, default=8765)
    args = ap.parse_args()
    if args.serve:
        serve(args.port)
    elif args.apply:
        apply_edits()
    else:
        build_html()


if __name__ == "__main__":
    main()
