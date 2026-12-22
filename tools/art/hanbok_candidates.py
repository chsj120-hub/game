#!/usr/bin/env python3
"""한복 고증 다시 그리기 — 옷 입은 인물이 나오는 그림(일러스트·인물 초상)을 FLUX.2 Klein 으로 후보 N장씩 만들고,
갤러리에서 고른 것만 본 파일로 바꾼다. 본 파일은 고르기 전까지 건드리지 않는다.

복식 규칙: tools/prompt_lib.py (HANBOK_F·HANBOK_M·GAT·ANCIENT, costume_full) → gen_asset_manifest 가 초상 CSV 에 넣음
           tools/art/klein_fill.py STYLE["illust"] (일러스트 공통 한복 안내)

  python tools/art/hanbok_candidates.py --status
  python tools/art/hanbok_candidates.py --kinds illust portrait --n 3      후보 만들기 → assets/_drafts/hanbok/
  python tools/art/hanbok_candidates.py --gallery                         갤러리 HTML 다시 만들기
  python tools/art/hanbok_candidates.py --apply picks.json                고른 후보로 바꾸기(이전 파일은 _drafts/hanbok/_prev/)

picks.json = {"ill_cp_c14_final_hl": 2, "cp_sejong": 1, ...}  (갤러리의 '고른 목록 복사' 버튼이 만들어 줌, 0 = 지금 그림 유지)
"""
import argparse
import csv
import hashlib
import html
import json
import shutil
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import klein_fill as K  # noqa: E402
from comfy_batch import Comfy  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = K.ROOT
OUT = ROOT / "assets" / "_drafts" / "hanbok"
PREV = OUT / "_prev"
LOG = OUT / "run.log"
PORTRAIT_CSV = ("portraits_companion", "portraits_hero", "portraits_npc")
STEPS = 4   # Klein 4B 는 4스텝 증류 모델 — 시험(2026-12-06)에서 더 늘려도 나아지지 않음


def targets(kinds):
    pr = K.prompts()
    rows = []
    if "illust" in kinds:
        with (K.PROMPTS / "illust.csv").open(encoding="utf-8-sig") as fh:
            for r in csv.DictReader(fh):
                if r["path"] in pr:
                    rows.append(("illust", r["id"], r["path"], pr[r["path"]]))
    if "portrait" in kinds:
        for f in PORTRAIT_CSV:
            with (K.PROMPTS / f"{f}.csv").open(encoding="utf-8-sig") as fh:
                for r in csv.DictReader(fh):
                    if r.get("costume") and r["path"] in pr:   # 복식 키가 있는 사람만(괴물·적 제외)
                        rows.append(("portrait", r["id"], r["path"], pr[r["path"]]))
    return rows


def cand_path(kind, rid, n):
    return OUT / kind / f"{rid}__{n}.png"


def generate(rows, n, limit):
    c = Comfy("http://127.0.0.1:8188")
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = [(k, rid, p, pr, i) for k, rid, p, pr in rows for i in range(1, n + 1) if not cand_path(k, rid, i).exists()]
    if limit:
        jobs = jobs[:limit]
    t0, ok = time.time(), 0
    for j, (kind, rid, path, prompt, i) in enumerate(jobs, 1):
        (w, h), _, rmbg = K.KIND[kind]
        seed = int(hashlib.md5(f"{rid}#hanbok{i}".encode()).hexdigest()[:8], 16)
        g = K.g_klein(prompt + K.EXTRA.get(kind, ""), w, h, seed, rmbg)
        g["8"]["inputs"]["steps"] = STEPS
        t = time.time()
        try:
            K.finish(c.run(g), kind, cand_path(kind, rid, i))
            ok += 1
            msg = f"✓ {rid}__{i}  {time.time() - t:.0f}s"
        except Exception as e:
            msg = f"✗ {rid}__{i}  {e}"[:300]
        line = f"[{j}/{len(jobs)}] {msg}"
        print(line, flush=True)
        with LOG.open("a", encoding="utf-8") as fh:
            fh.write(time.strftime("%H:%M:%S ") + line + "\n")
    print(f"끝: {ok}/{len(jobs)} · {(time.time() - t0) / 60:.0f}분 → {OUT}")


def gallery(rows, n):
    def rel(p):   # index.html(assets/_drafts/hanbok/) 기준 상대 경로
        p = Path(p)
        return p.relative_to(OUT).as_posix() if OUT in p.parents else "../../" + p.relative_to(ROOT / "assets").as_posix()
    cards = []
    for kind, rid, path, _ in rows:
        cur = ROOT / path.replace("res://", "")
        thumb = OUT / "_cur" / f"{rid}.jpg"   # 지금 그림 사본(갤러리 폴더 안에 있어야 미리보기 창에서도 보임)
        if cur.exists() and (not thumb.exists() or thumb.stat().st_mtime < cur.stat().st_mtime):
            thumb.parent.mkdir(parents=True, exist_ok=True)
            im = Image.open(cur).convert("RGBA")
            bg = Image.new("RGB", im.size, (255, 255, 255))
            bg.paste(im, mask=im.getchannel("A"))
            bg.thumbnail((640, 640))
            bg.save(thumb, quality=85)
        cells = [f'<label><input type="radio" name="{rid}" value="0" checked><img loading="lazy" src="{rel(thumb)}"><span>0 · 지금 그림</span></label>']
        for i in range(1, n + 1):
            cp = cand_path(kind, rid, i)
            if cp.exists():
                tp = OUT / "_thumb" / f"{cp.stem}.jpg"
                if not tp.exists() or tp.stat().st_mtime < cp.stat().st_mtime:
                    tp.parent.mkdir(parents=True, exist_ok=True)
                    im = Image.open(cp).convert("RGBA")
                    bg = Image.new("RGB", im.size, (255, 255, 255))
                    bg.paste(im, mask=im.getchannel("A"))
                    bg.thumbnail((640, 640))
                    bg.save(tp, quality=85)
                cells.append(f'<label><input type="radio" name="{rid}" value="{i}"><img loading="lazy" src="{rel(tp)}"><span>{i}</span></label>')
        cards.append(f'<section class="{kind}"><h3>{html.escape(rid)}</h3><div class="row">{"".join(cells)}</div></section>')
    page = f"""<!doctype html><meta charset="utf-8"><title>한복 후보 고르기</title>
<style>body{{font-family:sans-serif;margin:16px;background:#f4f4f4}}section{{background:#fff;margin:10px 0;padding:8px;border-radius:8px}}
.row{{display:flex;gap:8px;overflow-x:auto}}label{{cursor:pointer;text-align:center}}input{{display:none}}
img{{display:block;border:4px solid transparent;border-radius:6px;background:#ddd}}.illust img{{height:220px}}.portrait img{{height:300px}}
input:checked+img{{border-color:#e8590c}}#bar{{position:sticky;top:0;background:#222;color:#fff;padding:8px;z-index:9;border-radius:6px}}
button{{font-size:15px;padding:6px 14px}}textarea{{width:100%;height:60px}}</style>
<div id="bar">그림을 눌러 고르세요(주황 테두리 = 선택, 0 = 지금 그림 유지). <button onclick="dump()">고른 목록 복사</button>
<span id="cnt"></span><textarea id="out" readonly></textarea></div>
{''.join(cards)}
<script>
const K='hanbok_picks';const saved=JSON.parse(localStorage.getItem(K)||'{{}}');
for(const[k,v]of Object.entries(saved)){{const e=document.querySelector(`input[name="${{k}}"][value="${{v}}"]`);if(e)e.checked=true}}
document.addEventListener('change',e=>{{const s=JSON.parse(localStorage.getItem(K)||'{{}}');s[e.target.name]=+e.target.value;localStorage.setItem(K,JSON.stringify(s));count()}});
function picks(){{const o={{}};document.querySelectorAll('input:checked').forEach(e=>{{if(+e.value)o[e.name]=+e.value}});return o}}
function count(){{document.getElementById('cnt').textContent=' 바꿀 그림 '+Object.keys(picks()).length+'장'}}
function dump(){{const t=JSON.stringify(picks());document.getElementById('out').value=t;navigator.clipboard&&navigator.clipboard.writeText(t);}}
count();
</script>"""
    (OUT / "index.html").write_text(page, encoding="utf-8")
    print(f"갤러리: {OUT / 'index.html'}  ({len(rows)}개)")


def apply(rows, picks_file):
    picks = json.loads(Path(picks_file).read_text(encoding="utf-8"))
    by_id = {rid: (kind, path) for kind, rid, path, _ in rows}
    done = 0
    for rid, i in picks.items():
        if not i or rid not in by_id:
            continue
        kind, path = by_id[rid]
        src, dst = cand_path(kind, rid, int(i)), ROOT / path.replace("res://", "")
        if not src.exists():
            print(f"  ✗ 후보 없음 {src.name}")
            continue
        if dst.exists():
            PREV.mkdir(parents=True, exist_ok=True)
            shutil.copy2(dst, PREV / dst.name)
        shutil.copy2(src, dst)
        done += 1
    print(f"바꿈 {done}장 (이전 파일 → {PREV})")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--kinds", nargs="*", default=["illust", "portrait"])
    ap.add_argument("--n", type=int, default=3, help="그림마다 후보 수")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--gallery", action="store_true")
    ap.add_argument("--apply")
    a = ap.parse_args()
    rows = targets(set(a.kinds))
    if a.status:
        have = sum(cand_path(k, r, i).exists() for k, r, _, _ in rows for i in range(1, a.n + 1))
        print(f"대상 {len(rows)}개 · 후보 {have}/{len(rows) * a.n}")
        return
    if a.apply:
        apply(rows, a.apply)
        return
    if not a.gallery:
        generate(rows, a.n, a.limit)
    gallery(rows, a.n)


if __name__ == "__main__":
    main()
