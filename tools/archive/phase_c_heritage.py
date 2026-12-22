#!/usr/bin/env python3
"""Phase C: 511건 국가유산 설명 100% 완비 · 로어 게이트 대체 해금(lore_gate_alt) · 미니게임 다양화.

data/01_heritage.json 과 data/24_story.json 을 멱등 보강한다.
"""
import hashlib
import random
import re
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import SRC, load, save  # noqa: E402

CAT_KO = {
    "architecture": "건축·석조",
    "document": "전적·기록",
    "metal": "금속 공예",
    "ceramic_specialty": "도자·특산",
    "folk_craft": "민속·불상 공예",
    "scenic": "명승",
}
FACTION_NAME = {"yu": "유교", "bul": "불교", "seon": "선도"}


def h32(*parts):
    return int(hashlib.md5("|".join(map(str, parts)).encode()).hexdigest()[:8], 16)


def josa_wa(word):
    w = re.sub(r"[\s)\]』》」】]+$", "", word)
    if not w:
        return "와"
    c = w[-1]
    if "가" <= c <= "힣":
        return "과" if (ord(c) - 0xAC00) % 28 else "와"
    return "와"


def _strip_end_period(s):
    return s.strip().rstrip(".。")


def enrich_heritage_descriptions(her_doc, reg_doc, spec_doc, src):
    nodes = {n["id"]: n for n in reg_doc["nodes"]}
    regions = {r["id"]: r for r in reg_doc["regions"]}
    sp_by_reg = {}
    for sp in spec_doc.get("specialties", []):
        sp_by_reg.setdefault(sp.get("region", ""), []).append(sp["name"])

    curated = src.get("curated_desc", {})
    curated_cnt, generated_cnt = 0, 0

    for h in her_doc["heritage"]:
        hid = h["id"]
        if hid in curated:
            c = curated[hid]
            h["desc"] = c["desc"].strip()
            if not str(h.get("designation", "")).strip() and c.get("designation"):
                h["designation"] = c["designation"]
            pd = h.get("public_data")
            if not isinstance(pd, dict) or not pd.get("provider"):
                h["public_data"] = {
                    "provider": c.get("provider", "향토사료·전승"),
                    "license": "공공누리·사료참조",
                    "source_url": "",
                }
            curated_cnt += 1
        elif not str(h.get("desc", "")).strip():
            nd = nodes.get(h["node"], {})
            note = _strip_end_period(str(nd.get("note", "")))
            reg_name = regions.get(h["region"], {}).get("name", "조선 팔도")
            sps = sp_by_reg.get(h["region"], [])[:2]
            sp_txt = "·".join(sps) if sps else "토산 물산"
            if note:
                h["desc"] = f"{note}의 내력을 지닌 {reg_name} 고을이다. 예로부터 {sp_txt} 등이 나며 길손과 상인이 오가는 지역 거점이다."
            else:
                h["desc"] = f"{reg_name}의 주요 고을 읍치로, 백성의 안녕을 빌던 장승·서낭당과 함께 {sp_txt} 교역이 활발히 이루어졌다."
            if not str(h.get("designation", "")).strip():
                h["designation"] = "민속자료"
            pd = h.get("public_data")
            if not isinstance(pd, dict) or not pd.get("provider"):
                h["public_data"] = {
                    "provider": "대동여지도·읍지",
                    "license": "공공누리·사료참조",
                    "source_url": "",
                }
            generated_cnt += 1

    missing = [h["id"] for h in her_doc["heritage"] if not str(h.get("desc", "")).strip()]
    assert not missing, f"설명 누락 유산 남아 있음: {missing[:10]}"
    missing_des = [h["id"] for h in her_doc["heritage"] if not str(h.get("designation", "")).strip()]
    assert not missing_des, f"지정 구분 누락 유산 남아 있음: {missing_des[:10]}"
    return curated_cnt, generated_cnt


# ================================================================ 미니게임 다양화
RE_FORT = re.compile(r"산성|관문|진영|통제영|좌수영|진보|읍성|성지|6진|행주|덕진진|화북진|차귀진|별방진")
RE_RHYTHM = re.compile(r"굿|탈춤|사자놀음|우륵|영남루|죽서루|을밀대|연광정|월파루|인풍루|백상루|촉석루")
RE_CHILSEONG = re.compile(r"첨성대|참성단|제천단|신도안|성황당|삼성혈|삼성사|단군굴|칠성|방사탑")
RE_TIGHTROPE = re.compile(r"천지|천왕봉|천황봉|일출봉|구룡폭|삼부연|마이산|낙화암|서석대|삼수갑산|칠보산|조령|독도|울릉도")
RE_HERBAL = re.compile(r"석간수|약산|온천|오지 가마터")
RE_RIDDLE = re.compile(r"온달|보은의 종|도솔암|대왕암|서불과지|반구대")
RE_ABACUS = re.compile(r"개성부|강화유수부|동래현|덕원도호부|부령도호부|의주목|원산포|나주목|강경")
RE_TRIAL = re.compile(r"조선경국전|감영|목관아|포도청")
RE_TIMELINE = re.compile(
    r"숭례문|화성|만월대|경기전|어진|동구릉|융릉|영릉|종묘|장릉|정계비|실록|함흥\s*본궁|임영관|보통문|대동문|진남관|세병관|수로왕릉|동명왕릉"
)
RE_IDIOM = re.compile(r"오죽헌|규장각|추사|소쇄원|도산서원|소현서원|직지|간송본")
RE_TEMPLE_TEACH = re.compile(
    r"송광사|화엄사|법주사|수덕사|월정사|금산사|대흥사|통도사|부석사|보현사|석왕사|마곡사|갑사|내소사|실상사|백양사|쌍계사|고운사|선암사|범어사"
)

CHILSEONG_BASE = [
    [0.18, 0.30], [0.30, 0.42], [0.43, 0.38], [0.55, 0.47],
    [0.62, 0.70], [0.80, 0.66], [0.84, 0.44],
]


def choose_minigame(h, prev_mg):
    hid, nm, nt = h["id"], h["name"], h.get("node_type", "")
    if hid == "her_005":
        return "mg_janggyeong_vent"
    if hid == "her_013":
        return "mg_hangul_jamo"
    if nt == "wreck":
        return "mg_salvage"
    if RE_CHILSEONG.search(nm):
        return "mg_chilseong"
    if nt == "fort" or RE_FORT.search(nm):
        return "mg_pyeonjeon"
    if RE_RHYTHM.search(nm):
        return "mg_jeonggan"
    if RE_TIGHTROPE.search(nm):
        return "mg_tightrope"
    if nt == "spring" or RE_HERBAL.search(nm):
        return "mg_herbal_fire"
    if h.get("lore") == "설화" or RE_RIDDLE.search(nm):
        return "mg_dokkaebi_riddle"
    if RE_ABACUS.search(nm):
        return "mg_abacus"
    if RE_TRIAL.search(nm):
        return "mg_amhaeng_trial"
    if RE_TIMELINE.search(nm):
        return "mg_history_timeline"
    if RE_IDIOM.search(nm):
        return "mg_idiom"
    if prev_mg == "mg_heritage_quiz" and (h.get("faction") in FACTION_NAME or nt in ("temple", "stupa", "seowon")):
        return "mg_three_teachings"
    if prev_mg:
        return prev_mg
    if int(h.get("tier", 1)) >= 2:
        return "mg_heritage_quiz"
    return ""


def build_heritage_questions(h, all_her, regions, nodes):
    rng = random.Random(h32(h["id"], "hq"))
    qs = []

    def add_q(text, right, wrong):
        wr = [w for w in dict.fromkeys(wrong) if w != right][:3]
        if len(wr) < 3:
            return
        opts = [right] + wr
        rng.shuffle(opts)
        qs.append({"q": text, "options": opts, "answer": opts.index(right)})

    reg_name = regions[h["region"]]["name"]
    all_regs = [r["name"] for r in regions.values() if r["name"] != reg_name]
    add_q(f"{h['name']}이(가) 자리한 권역은?", reg_name, rng.sample(all_regs, 3))

    cat = h["category"]
    add_q(f"{h['name']}의 도감 분류는?", CAT_KO[cat], [v for k, v in CAT_KO.items() if k != cat])

    des = h.get("designation", "")
    if des in ("국보", "보물", "사적", "명승", "국가무형유산", "국보급"):
        add_q(f"{h['name']}의 지정 구분은?", des, [x for x in ("국보", "보물", "사적", "명승", "민속자료") if x != des])

    d = str(h.get("desc", "")).strip()
    if len(d) >= 20:
        others = [str(x.get("desc", "")).strip() for x in all_her if x["id"] != h["id"] and x["category"] == cat and len(str(x.get("desc", "")).strip()) >= 20]
        if len(others) >= 3:
            add_q(f"{h['name']}에 대한 설명으로 옳은 것은?", d, rng.sample(others, 3))

    nd = nodes.get(h["node"])
    if nd and h.get("hidden") is False:
        same_reg = [n["name"] for n in nodes.values() if n["region"] == h["region"] and n["id"] != nd["id"] and not n.get("hidden")]
        if len(same_reg) >= 3:
            add_q(f"{h['name']}을(를) 찾으려면 어느 거점으로 가야 하나?", nd["name"], rng.sample(same_reg, 3))

    return qs


def build_variant_params(mg_id, h, mg_cat, all_her, regions, nodes, prev_entry):
    t = int(h.get("tier", 1))
    s = h32(h["id"], "phase_c_mg")
    m = mg_cat[mg_id]
    impl = m["impl"]
    base = m.get("params", {})

    if prev_entry and prev_entry.get("minigame") == mg_id and prev_entry.get("params"):
        if impl == "quiz":
            p = dict(prev_entry["params"])
            # 기존 퀴즈 문항의 짧은 desc 기반 보기가 있으면 새 desc 반영 위해 재생성할 수도 있으나 bank 유효성 유지
            return p
        return dict(prev_entry["params"])

    if impl == "timing":
        zone = round(max(0.08, min(0.35, float(base.get("zone", 0.14)) * (1.0 - 0.07 * (t - 1)))), 3)
        spd = round(float(base.get("speed", 1.1)) * (1.0 + 0.08 * (t - 1)), 2)
        hits = int(base.get("hits", 3)) + (1 if t >= 4 else 0)
        att = max(hits + 1, int(base.get("attempts", 5)) + (1 if t >= 4 else 0))
        out = {"zone": zone, "speed": spd, "hits": hits, "attempts": att, "seed": s}
        if base.get("quality_bonus"):
            out["quality_bonus"] = True
        return out

    if impl == "gauge":
        b = list(base.get("band", [45, 65]))
        span = max(10, (b[1] - b[0]) - max(0, t - 2) * 2)
        mid = (b[0] + b[1]) / 2.0
        lo = max(10, int(round(mid - span / 2.0)))
        hi = min(90, int(round(mid + span / 2.0)))
        if hi <= lo:
            lo, hi = 40, 60
        out = {
            "mode": base.get("mode", "hold"),
            "band": [lo, hi],
            "drift": int(base.get("drift", 15)) + t,
            "control": int(base.get("control", 45)),
            "hold_ratio": round(min(0.75, float(base.get("hold_ratio", 0.6)) + 0.02 * (t - 1)), 2),
        }
        if base.get("label"):
            out["label"] = base["label"]
        return out

    if impl == "rhythm":
        return {"seed": s, "gap_min": round(max(0.30, 0.50 - 0.04 * t), 2), "gap_max": round(max(0.50, 0.82 - 0.05 * t), 2)}

    if impl == "trace":
        rng = random.Random(s)
        if mg_id == "mg_chilseong":
            pts = [[round(min(0.88, max(0.12, p[0] + rng.uniform(-0.03, 0.03))), 2),
                    round(min(0.85, max(0.15, p[1] + rng.uniform(-0.03, 0.03))), 2)] for p in CHILSEONG_BASE]
            return {"points": pts, "ordered": False, "no_cross": True, "radius": max(28, 38 - 2 * t)}
        pts = list(base.get("points", CHILSEONG_BASE))
        return {"points": pts, "ordered": True, "no_cross": False, "radius": max(26, 38 - 2 * t)}

    if impl == "rubbing":
        return {"coverage": round(min(0.92, 0.72 + 0.04 * t), 2), "brush": max(28, 46 - 3 * t), "sheet": 20 + s % 80}

    if impl == "sliding":
        return {"size": 3 if t <= 2 else (4 if t <= 4 else 5), "image": f"res://assets/minigames/heritage/{h['id']}.png", "image_fallback": base.get("image", "")}

    if impl == "quiz":
        cat_bank = list(base.get("bank", []))
        her_bank = build_heritage_questions(h, all_her, regions, nodes)
        seen_q = set()
        merged = []
        # 유산 고유 문항 2~3개 + 테마 문항 혼합
        for item in her_bank[:3] + cat_bank + her_bank[3:]:
            if item["q"] not in seen_q:
                seen_q.add(item["q"])
                merged.append(item)
        need = min(max(1, len(merged) - 1) if len(merged) >= 3 else len(merged), 2 if t <= 2 else (3 if t <= 4 else 4))
        out = {"bank": merged, "need": need, "note": f"— {h['name']}"}
        if base.get("note"):
            out["note"] = f"{base['note']} ({h['name']})"
        return out

    return {}


def diversify_minigames(her_doc, story_doc, mg_doc, reg_doc):
    all_her = her_doc["heritage"]
    regions = {r["id"]: r for r in reg_doc["regions"]}
    nodes = {n["id"]: n for n in reg_doc["nodes"]}
    mg_cat = {m["id"]: m for m in mg_doc["minigames"] + story_doc.get("minigames", [])}
    old_mv = story_doc.get("mg_variants", {})
    new_mv = {}

    # 대상: 기존 mg_variants 전부 + T3~T5 미배정 전부 + 퀘스트팩/큐레이션 T2
    for h in all_her:
        hid = h["id"]
        prev = old_mv.get(hid)
        should_have = (
            hid in old_mv
            or int(h.get("tier", 1)) >= 3
            or hid.startswith(("her_jeolla_", "her_chungcheong_", "her_gyeongsang_", "her_gangwon_", "her_gyeonggi_", "her_hwanghae_", "her_hamgyeong_", "her_national_"))
            or hid in ("her_018", "her_020", "her_021", "her_038", "her_061", "her_075", "her_130", "her_131", "her_133", "her_137", "her_139")
        )
        if not should_have:
            continue
        prev_mg = prev.get("minigame", "") if prev else ""
        mg_id = choose_minigame(h, prev_mg)
        if not mg_id or mg_id not in mg_cat:
            continue
        params = build_variant_params(mg_id, h, mg_cat, all_her, regions, nodes, prev)
        new_mv[hid] = {"minigame": mg_id, "params": params}

    story_doc["mg_variants"] = new_mv
    return Counter(v["minigame"] for v in new_mv.values())


# ================================================================ 로어 게이트 대체 해금
def knowledge_for_heritage(h):
    f = h.get("faction", "")
    if f in ("yu", "bul", "seon"):
        return f
    nt = h.get("node_type", "")
    cat = h["category"]
    if nt in ("temple", "stupa"):
        return "bul"
    if nt == "seowon" or cat == "document":
        return "yu"
    if nt == "shrine" or cat == "folk_craft":
        return "seon"
    if cat in ("metal", "ceramic_specialty"):
        return "gong"
    return "sa"


def build_lore_gate_alt(her_doc, story_doc, reg_doc, src):
    her_by_id = {h["id"]: h for h in her_doc["heritage"]}
    lm_ids = {lm["id"] for n in reg_doc["nodes"] for lm in n.get("landmarks", [])}
    keep_only = set(src.get("lore_gate_keep_quest_only", []))
    explicit = src.get("lore_gate_alt_explicit", {})

    alt = {}
    for hid in story_doc.get("lore_gate", {}):
        if hid in keep_only:
            continue
        h = her_by_id[hid]
        if hid in explicit:
            rule = dict(explicit[hid])
            if rule["type"] == "landmark":
                assert rule["id"] in lm_ids, f"lore_gate_alt 랜드마크 누락: {rule['id']}"
            elif rule["type"] == "heritage":
                assert rule["id"] in her_by_id and rule["id"] != hid, f"lore_gate_alt 유산 누락/순환: {rule['id']}"
            alt[hid] = rule
        else:
            t = int(h.get("tier", 4))
            alt[hid] = {
                "type": "knowledge",
                "key": knowledge_for_heritage(h),
                "level": 5 if t <= 4 else 7,
            }

    story_doc["lore_gate_alt"] = alt
    return Counter(v["type"] for v in alt.values()), len(keep_only)


def main():
    her_doc = load("01_heritage.json")
    story_doc = load("24_story.json")
    mg_doc = load("21_minigames.json")
    reg_doc = load("regions.json")
    spec_doc = load("03_specialties.json")
    src = load(SRC / "phase_c_heritage.json") if (SRC / "phase_c_heritage.json").exists() else {}

    cur_n, gen_n = enrich_heritage_descriptions(her_doc, reg_doc, spec_doc, src)
    mg_dist = diversify_minigames(her_doc, story_doc, mg_doc, reg_doc)
    alt_dist, kept_n = build_lore_gate_alt(her_doc, story_doc, reg_doc, src)

    save("01_heritage.json", her_doc)
    save("24_story.json", story_doc)
    print(
        f"[phase_c_heritage] 설명 {len(her_doc['heritage'])}/511 (큐레이션 {cur_n}, 지리지 보강 {gen_n}) · "
        f"미니게임 {sum(mg_dist.values())}건/{len(mg_dist)}종 · 로어게이트 대체 {sum(alt_dist.values())}건(전용 {kept_n})"
    )


if __name__ == "__main__":
    main()
