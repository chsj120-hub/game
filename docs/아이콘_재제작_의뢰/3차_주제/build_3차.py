"""3차 회신 생성: 제미나이 2차 회신에 Claude가 쓴 분류별 주제(3차_주제/*.tsv)를 덮어쓴다.
사용: python build_3차.py  (같은 폴더의 *.tsv 전부 반영, 05_회신_3차.csv 갱신)
"""
import csv, glob, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.dirname(HERE)
SRC = os.path.join(BASE, "05_회신_2차_제미나이.csv")
OUT = os.path.join(BASE, "05_회신_3차.csv")
REF_FIX = os.path.join(HERE, "refs_fix.tsv")  # id<TAB>파일;파일  (빈 값이면 지움)

subj = {}
for f in glob.glob(os.path.join(HERE, "*.tsv")):
    if os.path.basename(f) == "refs_fix.tsv":
        continue
    for line in open(f, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.strip():
            i, s = line.split("\t", 1)
            subj[i] = s.strip()
refs = {}
if os.path.exists(REF_FIX):
    for line in open(REF_FIX, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.strip():
            p = line.split("\t")
            refs[p[0]] = p[1] if len(p) > 1 else ""

rd = csv.DictReader(open(SRC, encoding="utf-8-sig"))
cols = rd.fieldnames
rows = list(rd)
n = 0
for r in rows:
    i = r["대상_id"]
    if i in subj:
        r["새_영어_주제"] = subj[i]
        for k in ("참고이미지_URL1", "참고이미지_URL2", "참고이미지_URL3"):
            if "google.com/search" in r[k] or "pageNo=1_1_1_1" in r[k]:
                r[k] = ""
        r["이용조건(공공누리/CC/불명)"] = r["이용조건(공공누리/CC/불명)"] if r["참고이미지_URL1"] else "refs 직접 확인 필요"
        r["비고"] = "3차 Claude 작성"
        n += 1
    if i in refs:
        r["저장파일(refs/)"] = refs[i]
w = csv.DictWriter(open(OUT, "w", encoding="utf-8-sig", newline=""), fieldnames=cols, quoting=csv.QUOTE_ALL)
w.writeheader()
w.writerows(rows)
bad = [i for i, s in subj.items() if re.search(r"[가-힣]|such as", s)]
print("덮어쓴 행", n, "/ 주제 제공", len(subj), "/ 한글·나열 의심", bad)
