#!/usr/bin/env python3
"""한복 기준 그림 → LoRA 학습용 캡션(.txt)과 Civitai 업로드 zip.

  python tools/art/hanbok_captions.py
입력: docs/한복_기준그림_프롬프트.md 의 '항목 프롬프트' 문장(번호 01~24)
      assets/concept/hanbok_ref/<번호>_<id>_<n>.png  (_rejected/ 는 제외)
결과: 같은 이름의 .txt  ("jsnhanbok style, <문장>, <뷰 설명>")
      assets/concept/hanbok_ref_lora.zip  (png + txt 만)
"""
import re
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOC = ROOT / "docs" / "한복_기준그림_프롬프트.md"
REF = ROOT / "assets" / "concept" / "hanbok_ref"
ZIP = ROOT / "assets" / "concept" / "hanbok_ref_lora.zip"
TRIGGER = "jsnhanbok style"
SCENE = {"23", "24"}   # 배경(사람 없음/적음)


def sentences():
    text = DOC.read_text(encoding="utf-8")
    block = text.split("## 항목 프롬프트", 1)[1].split("```", 2)[1]
    out = {}
    for line in block.splitlines():
        m = re.match(r"^(\d\d) (.+)$", line.strip())
        if m:
            s = re.sub(r"\s*\(끝에 추가:.*?\)\s*$", "", m.group(2)).strip()
            # 캡션은 '보이는 것'만: 생성용 금지 문구(Not …, ; no …)는 뺀다
            s = re.sub(r"\.?\s*Not [^.]*\.?$", "", s)
            s = re.sub(r";\s*no [^;]*$", "", s)
            s = re.sub(r";\s*no modern objects", "", s)
            out[m.group(1)] = s.strip().rstrip(".")
    return out


def main():
    sent = sentences()
    pngs = sorted(p for p in REF.glob("[0-9][0-9]_*.png"))
    missing = []
    for p in pngs:
        num = p.name[:2]
        if num not in sent:
            missing.append(p.name)
            continue
        tail = ("game background illustration" if num in SCENE
                else "full body, standing, plain white background, game character illustration")
        p.with_suffix(".txt").write_text(f"{TRIGGER}, {sent[num]}, {tail}\n", encoding="utf-8")
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED) as z:
        for p in pngs:
            z.write(p, p.name)
            t = p.with_suffix(".txt")
            if t.exists():
                z.write(t, t.name)
    print(f"캡션 {len(pngs) - len(missing)}개 · 문장 없음 {missing} · zip {ZIP.stat().st_size // 1024} KB → {ZIP}")


if __name__ == "__main__":
    main()
