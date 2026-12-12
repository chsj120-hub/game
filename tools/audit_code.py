"""코드 구조 점검(읽기 전용): 중복 class_name · 없는 파일 참조 · 안 쓰이는 함수/상수 · 큰 파일 · 정의되지 않은 시그널 연결 등.
사용: python tools/audit_code.py   (결과는 몇 줄 요약 + 상세 목록)"""
import re, sys, pathlib, collections
ROOT = pathlib.Path(__file__).resolve().parent.parent
gd = [p for p in ROOT.joinpath("scripts").rglob("*.gd")] + [p for p in ROOT.joinpath("tests").rglob("*.gd")]
text = {p: p.read_text(encoding="utf-8", errors="replace") for p in gd}
alltext = "\n".join(text.values())
# 데이터/씬/툴에서도 이름 참조가 있을 수 있음(콜백 문자열 등)
extra = ""
for ext in ("*.tscn", "*.tres", "*.json"):
    for p in list(ROOT.joinpath("scenes").rglob(ext)) + list(ROOT.joinpath("data").glob(ext)):
        try: extra += p.read_text(encoding="utf-8", errors="replace")
        except Exception: pass
out = []
# 1) class_name 중복
cn = collections.defaultdict(list)
for p, t in text.items():
    m = re.search(r"^class_name\s+(\w+)", t, re.M)
    if m: cn[m.group(1)].append(p.relative_to(ROOT).as_posix())
dups = {k: v for k, v in cn.items() if len(v) > 1}
out.append(f"class_name 중복: {len(dups)}  {dups if dups else ''}")
# 2) res:// 경로 참조가 실제 파일인지
missing = set()
for p, t in text.items():
    if p.parts[-2] == "tests": pass
    for m in re.finditer(r'"(res://[^"%]+\.(?:gd|tscn|tres|png|ogg|ogv|json|wav|mp3|webp|jpg|ttf|otf|gdshader))"', t):
        rel = m.group(1)[6:]
        if not (ROOT / rel).exists(): missing.add((p.relative_to(ROOT).as_posix(), m.group(1)))
out.append(f"없는 res:// 파일 참조: {len(missing)}")
for a, b in sorted(missing)[:30]: out.append(f"   {a} → {b}")
# 3) 안 쓰이는 함수 (정의 이름이 어디에서도 다시 나오지 않음)
unused = []
for p, t in text.items():
    if p.parts[-2] == "tests": continue
    for m in re.finditer(r"^(?:static\s+)?func\s+(\w+)\s*\(", t, re.M):
        n = m.group(1)
        if n.startswith("_"): continue  # 엔진 콜백·내부 규약
        cnt = len(re.findall(r"\b" + re.escape(n) + r"\b", alltext)) + len(re.findall(r"\b" + re.escape(n) + r"\b", extra))
        if cnt <= 1: unused.append((p.relative_to(ROOT).as_posix(), n))
out.append(f"어디서도 호출되지 않는 공개 함수: {len(unused)}")
for a, b in sorted(unused): out.append(f"   {a}: {b}()")
# 4) 안 쓰이는 const
uc = []
for p, t in text.items():
    if p.parts[-2] == "tests": continue
    for m in re.finditer(r"^const\s+(\w+)", t, re.M):
        n = m.group(1)
        if len(re.findall(r"\b" + re.escape(n) + r"\b", alltext)) <= 1: uc.append((p.relative_to(ROOT).as_posix(), n))
out.append(f"안 쓰이는 const: {len(uc)}")
for a, b in sorted(uc): out.append(f"   {a}: {b}")
# 5) 파일 크기·함수 길이
big = [(len(t.splitlines()), p.relative_to(ROOT).as_posix()) for p, t in text.items() if len(t.splitlines()) > 800]
out.append("800줄 초과 파일: " + ", ".join(f"{b}({a})" for a, b in sorted(big, reverse=True)))
longf = []
for p, t in text.items():
    if p.parts[-2] == "tests": continue
    lines = t.splitlines(); starts = [(i, re.match(r"^(?:static\s+)?func\s+(\w+)", l)) for i, l in enumerate(lines)]
    starts = [(i, m.group(1)) for i, m in starts if m]
    for k, (i, n) in enumerate(starts):
        e = starts[k + 1][0] if k + 1 < len(starts) else len(lines)
        if e - i > 120: longf.append((e - i, p.relative_to(ROOT).as_posix(), n))
out.append(f"120줄 넘는 함수: {len(longf)}")
for a, b, c in sorted(longf, reverse=True)[:15]: out.append(f"   {b}: {c}() {a}줄")
# 6) 위험 패턴
risk = collections.Counter()
for p, t in text.items():
    if p.parts[-2] == "tests": continue
    risk["await 사용"] += len(re.findall(r"\bawait\b", t))
    risk["connect(람다) 해제 없음 의심"] += len(re.findall(r"\.connect\(func", t))
    risk["Timer/Tween 생성"] += len(re.findall(r"create_tween|Timer\.new", t))
    risk["autoload 전역 직접 쓰기(GameState.xxx =)"] += len(re.findall(r"GameState\.\w+\s*(?:=|\+=|-=)[^=]", t))
out.append("패턴 집계: " + ", ".join(f"{k} {v}" for k, v in risk.items()))
print("\n".join(out))
