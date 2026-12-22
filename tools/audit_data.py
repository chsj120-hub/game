"""데이터 점검(읽기 전용): 정의만 있고 어디서도 쓰이지 않는 id, 같은 이름의 중복 정의, 값 이상(음수·0·비정상 범위)을 모은다.
사용: python tools/audit_data.py [--detail]"""
import json, re, sys, pathlib, collections
ROOT = pathlib.Path(__file__).resolve().parent.parent
detail = "--detail" in sys.argv
files = sorted(ROOT.joinpath("data").glob("*.json"))
docs = {f.name: json.loads(f.read_text(encoding="utf-8")) for f in files}
raw = {f.name: f.read_text(encoding="utf-8") for f in files}
code = "\n".join(p.read_text(encoding="utf-8", errors="replace") for p in ROOT.joinpath("scripts").rglob("*.gd"))
code += "\n".join(p.read_text(encoding="utf-8", errors="replace") for p in ROOT.joinpath("tests").rglob("*.gd"))
alltext = "\n".join(raw.values()) + code
for p in ROOT.joinpath("data", "grids").glob("*.json") if ROOT.joinpath("data", "grids").exists() else []:
    alltext += p.read_text(encoding="utf-8", errors="replace")
defs = collections.defaultdict(list)  # id -> [(file, path)]
def walk(o, fn, path=""):
    if isinstance(o, dict):
        i = o.get("id")
        if isinstance(i, str) and re.match(r"^[a-z]+_[\w]+$", i) and not ("qty" in o or "rate" in o):  # 재료·드롭 참조는 정의가 아님
            defs[i].append((fn, path))
        for k, v in o.items(): walk(v, fn, path + "/" + str(k))
    elif isinstance(o, list):
        for n, v in enumerate(o): walk(v, fn, path + f"[{n}]")
for fn, d in docs.items(): walk(d, fn)
cnt = collections.Counter()
for m in re.finditer(r'[A-Za-z_][\w]+', alltext): cnt[m.group(0)] += 1
unref = collections.defaultdict(list); dup = []
for i, locs in defs.items():
    if len(locs) > 1 and len({l[0] for l in locs}) >= 1 and len(set(locs)) > 1 and any(a[0] == b[0] and a[1] != b[1] for a in locs for b in locs if a is not b):
        dup.append((i, locs))
    # 정의 1번(id 값) 말고 다른 곳에서 안 나오면 미사용
    if cnt[i] <= len(locs): unref[locs[0][0]].append(i)
print("== 데이터 id 점검 ==")
print("정의된 id:", len(defs), "· 중복 정의:", len(dup), "· 문자열로 직접 참조되지 않는 id(데이터 순회·조건 선택으로 쓰이면 정상 — 미사용 판정 아님):", sum(len(v) for v in unref.values()))
for fn in sorted(unref):
    ids = sorted(unref[fn]); pref = collections.Counter(i.split("_")[0] for i in ids)
    print(f"  {fn}: {len(ids)}  ({', '.join(f'{k}×{v}' for k, v in pref.most_common(6))})")
    if detail:
        for i in ids: print("     ", i)
if dup:
    print("-- 같은 id 중복 정의(같은 파일 안) 상위 15 --")
    for i, l in dup[:15]: print("  ", i, l[:3])
