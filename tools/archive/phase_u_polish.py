#!/usr/bin/env python3
"""Phase U: P0/P1 인게임 대사 일괄 정제 · 반복 문구 다양화 · 주인공 3인 분기(hero_variants) · 도움말 최신화 · 동료 77명 한마디.

- 원시 ID(ND_*/cp_*) 전수 치환, 받침 조사 교정, 개발 메타어 제거
- 73~138회 반복 상투구를 문맥별 6~8종 변주로 분산(인접 지역/동일 권역 편중 완화)
- '함께 걸어온~' / '이제 서로를 온전히~' 등 승급·인연 대사에 김만덕/박문수/전우치 hero_variants 적용
- 23_tutorial.json 도움말 10편 최신화
- 27_road_events.json 동료 77명 전원 야영/명소 한마디 완비
- 멱등 실행 보장
"""
import hashlib
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import DATA, ROOT, SRC, load, save  # noqa: E402

ABSORBED_NODE_NAMES = {
    "ND_06_STUPA_BUYEOJEONGRIMSAJIOCHEUNGSEOKTAP": "부여 정림사지 오층석탑",
    "ND_08_SCENIC_SUNCHEONSEONAMSASEUNGSEONGYO": "순천 선암사 승선교",
    "ND_09_SHRINE_ANDONGHAHOETALMITBYEONGSANTAL": "안동 하회마을",
    "ND_10_RUIN_TONGYEONG12GONGBANGYETTEO": "통영 통제영 12공방",
    "ND_11_SHRINE_BONGSANTALCHUMSEONGHWANGDANG": "봉산 탈춤 마당",
    "ND_14_FORT_UIJUJEONGGUNYEONG": "의주 정군영",
    "ND_02_SCENIC_SUWONHWASEONGPALDALMUN": "수원화성 팔달문",
    "ND_04_SEOWON_GANGREUNGOJUKHEON": "강릉 오죽헌",
    "ND_12_SCENIC_HAEJUGUWOLSANSAMSEONGSA": "구월산 삼성사",
}

BATCHIM_SKIP_NOUNS = {
    "누군가", "우물가", "바닷가", "강가", "길가", "지략가", "문장가", "사상가", "전문가",
    "실학가", "예술가", "사업가", "정치가", "사학가", "건축가", "도예가", "작가", "대가",
    "화가", "명가", "대가", "상가", "농가", "초가", "기가", "전가", "추가", "평가",
    "사과", "결과", "효과", "통과", "경과", "불과", "부과", "초과", "인과", "정과",
    "다과", "한과", "방과", "문과", "무과", "잡과", "과거", "피해", "의뢰",
}

V_STEM_ENDS = (
    "하", "되", "있", "없", "같", "보", "오", "가", "주", "나", "서", "내", "지", "들", "먹", "받",
    "잡", "찾", "만", "살", "알", "모", "크", "작", "많", "적", "좋", "싫", "길", "짧", "높", "낮",
    "깊", "넓", "좁", "붉", "푸", "희", "검", "밝", "뜨", "차", "시", "쓰", "달", "짜", "맵",
    "할", "한", "하는", "했던", "싶", "않", "못", "안", "잘", "다", "또", "더", "덜", "곧", "참",
    "늘", "왜", "뭐", "그", "이", "저", "여기", "거기", "저기", "우리", "서로", "모두", "아무",
    "함께", "같이", "이미", "벌써", "아직", "다시", "비로소", "겨우", "마침", "과연", "설마",
    "제발", "부디", "어서", "얼른", "빨리", "있는", "없는", "되는", "가는", "오는", "보는",
    "주는", "받는", "찾는", "듣는", "먹는", "쓰는", "남는", "담는", "품는", "읽는", "믿는",
    "걷는", "묻는", "닫는", "얻는", "깨닫는", "빛나는", "지나는", "떠나는", "만나는", "끝나는",
    "인가", "던가", "는가", "건가", "뭔가", "누군가", "어딘가", "언젠가", "어쩐가", "아닌가",
)


def has_batchim(ch: str):
    if not ch:
        return None
    code = ord(ch)
    if 0xAC00 <= code <= 0xD7A3:
        return (code - 0xAC00) % 28 != 0
    return None


def josa(word: str, p_yes: str, p_no: str) -> str:
    w = str(word or "").strip()
    for ch in reversed(w):
        b = has_batchim(ch)
        if b is not None:
            return p_yes if b else p_no
    return p_no


def idx_for(seed: str, n: int) -> int:
    return int(hashlib.md5(seed.encode("utf-8")).hexdigest()[:8], 16) % n


def fix_particles(s: str) -> str:
    if not s:
        return s
    # 명시적 오탈자 및 동적 결합 조사 교정
    explicit = [
        ("노인가 ", "노인이 "),
        ("어르신가 ", "어르신이 "),
        ("장인가 ", "장인이 "),
        ("아낙가 ", "아낙이 "),
        ("놀이꾼가 ", "놀이꾼이 "),
        ("서생가 ", "서생이 "),
        ("안내인가 ", "안내인이 "),
        ("이웃가 ", "이웃이 "),
        ("양소유이 ", "양소유가 "),
        ("양소유이오", "양소유오"),
        ("복원를 ", "복원을 "),
        ("도공와 ", "도공과 "),
        ("선생님와 ", "선생님과 "),
        ("겨루기을", "겨루기를"),
        ("이야기을", "이야기를"),
    ]
    for a, b in explicit:
        s = s.replace(a, b)

    # '고맙소. OOO으로 가 보겠소' 변환 시 '으' 잔여 보정
    s = re.sub(r"([가-힣]+)으\s+(일대를|쪽으로)", lambda m: f"{m.group(1)} {m.group(2)}", s)

    # 미결정 괄호 조사 을(를)·이(가)·은(는)·과(와) 해소
    def _pair_repl(m):
        pre, pair = m.group(1), m.group(2)
        base = re.sub(r"(?:\([^)]*\))+$", "", pre) or pre
        b = False
        for ch in reversed(base):
            hb = has_batchim(ch)
            if hb is not None:
                b = hb
                break
        if pair == "을(를)":
            return pre + ("을" if b else "를")
        if pair == "이(가)":
            return pre + ("이" if b else "가")
        if pair == "은(는)":
            return pre + ("은" if b else "는")
        if pair == "과(와)":
            return pre + ("과" if b else "와")
        return m.group(0)

    s = re.sub(r"(\S+?)(을\(를\)|이\(가\)|은\(는\)|과\(와\))", _pair_repl, s)

    # 일반 '명사+와 함께', '명사+를/을/가/이/과' 보정
    def repl(m):
        w, p, tail = m.group(1), m.group(2), m.group(3)
        wp = w + p
        if wp in BATCHIM_SKIP_NOUNS or w.endswith(V_STEM_ENDS):
            return m.group(0)
        b = has_batchim(w[-1])
        if b is None:
            return m.group(0)
        if p == "가" and b:
            return f"{w}이{tail}"
        if p == "를" and b:
            return f"{w}을{tail}"
        if p == "와" and b and (tail.startswith(" 함께") or w.endswith(("공", "견", "청", "점", "실", "향", "인", "신", "왕", "군", "감", "사", "장", "원"))):
            return f"{w}과{tail}"
        return m.group(0)

    s = re.sub(r"([가-힣]{2,})(가|를|와)(\s|$|[,.!?])", repl, s)
    return s


def strip_meta_words(s: str) -> str:
    if not s:
        return s
    s = re.sub(r"\[(?:채집|제작)\s*\d+\]\s*", "", s)
    s = re.sub(r"\[(?:\d단계·(?:채집|제작))\]\s*", "", s)
    s = re.sub(r"\(채집\([^)]*\)\)", "", s)
    s = s.replace("【코믹 각색】 ", "").replace("【코믹 각색】", "")
    s = s.replace("【설화·구전】 ", "").replace("【설화·구전】", "")
    repls = [
        ("리듬 미니게임으로", "장단 맞추기로"),
        ("리듬 미니게임", "장단 맞추기"),
        ("탁본 미니게임", "탁본 작업"),
        ("미니게임으로", "솜씨 겨루기로"),
        ("미니게임", "솜씨 겨루기"),
        ("숨은 명소 노드와", "숨은 명소와"),
        ("숨은 명소 노드", "숨은 명소"),
        ("탐험 루트를", "탐험 길을"),
        ("해상 루트를", "바닷길을"),
        ("해상 루트", "바닷길"),
        ("해상루트를", "바닷길을"),
        ("해상루트", "바닷길"),
        ("바람길 노드를", "바람길 고갯길을"),
        ("바람길 노드", "바람길 고갯길"),
        ("루트를", "길을"),
        ("3티어 이상으로", "3단계 이상으로"),
        ("최강 히든 보스 ", "숨겨진 전설의 강적 "),
        ("서사를 완성한다", "여정의 뜻을 이룬다"),
        ("착호갑사의 서사", "착호갑사의 발자취"),
        ("작은 선의와 연대로", "서로를 돕는 마음으로"),
        ("퀴즈 통과", "문답 통과"),
        ("코믹하게", "유쾌하게"),
        ("코믹", "유쾌한"),
        ("의식 완료 및 붉은 적색포 찾기 퀘스트", "의식과 붉은 적색포 찾기 일감"),
        ("퀘스트.", "여정입니다."),
        ("퀘스트입니다.", "여정입니다."),
        ("퀘스트", "의뢰"),
    ]
    for a, b in repls:
        s = s.replace(a, b)
    s = re.sub(r"\s{2,}", " ", s).strip()
    return s


def replace_raw_ids(s: str, node_names: dict, comp_names: dict) -> str:
    if not s:
        return s
    for nid, nm in node_names.items():
        if nid in s:
            s = s.replace(nid, nm)
    for nid, nm in ABSORBED_NODE_NAMES.items():
        if nid in s:
            s = s.replace(nid, nm)
    s = re.sub(r"ND_\d{2}_[A-Z0-9_]+", "인근 고을", s)
    for cid, nm in comp_names.items():
        s = s.replace(f"({cid})", "")
        s = s.replace(cid, nm)
    return s


NOUN_MEMO_END = {
    "채집": "채집해 보겠습니다.",
    "수집": "모아 보겠습니다.",
    "전달": "전해 드리겠습니다.",
    "배달": "안전히 전해 드리겠습니다.",
    "제작": "정성껏 만들어 보겠습니다.",
    "구입": "구해 보겠습니다.",
    "납품": "빠짐없이 건네 드리겠습니다.",
    "발견": "찾아보겠습니다.",
    "탐색": "꼼꼼히 살펴보겠습니다.",
    "확인": "확인해 보겠습니다.",
    "준비": "미리 챙겨 두겠습니다.",
    "수리": "손보겠습니다.",
    "조달": "마련해 보겠습니다.",
    "완수": "끝까지 완수하겠습니다.",
    "이동": "쪽으로 이동하겠습니다.",
    "해독": "해독해 보겠습니다.",
    "호위": "안전히 모시겠습니다.",
    "제사": "정성껏 올리겠습니다.",
}

VERB_MEMO_END = [
    ("향했다.", "향했습니다."),
    ("들어섰다.", "들어섰습니다."),
    ("살폈다.", "살폈습니다."),
    ("마쳤다.", "마쳤습니다."),
    ("회수했다.", "회수했습니다."),
    ("되새겼다.", "되새겼습니다."),
    ("확인했다.", "확인했습니다."),
    ("해독했다.", "해독했습니다."),
    ("모았다.", "모았습니다."),
    ("치렀다.", "치렀습니다."),
    ("마주했다!", "마주했습니다!"),
    ("넘어섰다!", "넘어섰습니다!"),
    ("시작한다.", "시작하겠습니다."),
    ("도전한다.", "도전해 보겠습니다."),
    ("완성한다.", "완성하겠습니다."),
    ("조사한다.", "조사해 보겠습니다."),
    ("활용한다.", "활용하겠습니다."),
    ("활성화한다.", "활성화해 보겠습니다."),
    ("확인한다.", "확인하겠습니다."),
    ("정리한다.", "정리하겠습니다."),
    ("계산한다.", "계산해 보겠습니다."),
    ("진행한다.", "진행하겠습니다."),
    ("전달한다.", "전해 드리겠습니다."),
    ("준비한다.", "준비하겠습니다."),
    ("구한다.", "구하겠습니다."),
    ("마련한다.", "마련하겠습니다."),
    ("기록한다.", "기록해 두겠습니다."),
    ("모은다.", "모아 보겠습니다."),
    ("찾는다.", "찾아보겠습니다."),
    ("살핀다.", "살펴보겠습니다."),
    ("묻는다.", "여쭈어 보겠습니다."),
    ("전한다.", "전해 드리겠습니다."),
    ("건넨다.", "건네 드리겠습니다."),
    ("올린다.", "올리겠습니다."),
    ("드린다.", "드리겠습니다."),
    ("다녀온다.", "다녀오겠습니다."),
    ("받는다.", "받겠습니다."),
    ("준다.", "드리겠습니다."),
    ("잇는다.", "이어 가겠습니다."),
    ("돕는다.", "돕겠습니다."),
    ("지킨다.", "지켜 보겠습니다."),
    ("나눈다.", "나누겠습니다."),
    ("나선다.", "나서겠습니다."),
    ("치른다.", "치르겠습니다."),
    ("가린다.", "가리겠습니다."),
    ("밝힌다.", "밝히겠습니다."),
    ("이른다.", "이르겠습니다."),
    ("만든다.", "만들어 보겠습니다."),
    ("얻는다.", "얻겠습니다."),
    ("낸다.", "내겠습니다."),
    ("연다.", "열겠습니다."),
    ("푼다.", "풀어 보겠습니다."),
    ("짠다.", "짜 보겠습니다."),
    ("맞춘다.", "맞춰 보겠습니다."),
    ("남긴다.", "남기겠습니다."),
    ("검산한다.", "검산하겠습니다."),
    ("붙인다.", "이어 붙이겠습니다."),
    ("따른다.", "따르겠습니다."),
    ("채운다.", "채우겠습니다."),
    ("다독인다.", "다독여 드리겠습니다."),
    ("말린다.", "말려 보겠습니다."),
    ("파악한다.", "파악하겠습니다."),
    ("남는다.", "남겠습니다."),
    ("띄운다.", "띄워 보겠습니다."),
    ("삼는다.", "삼아 보겠습니다."),
    ("한다.", "하겠습니다."),
    ("된다.", "되겠습니다."),
    ("본다.", "보겠습니다."),
]

RECHOK_HERO_LINES = [
    "서둘러 길을 재촉하겠습니다.",
    "지체하지 않고 곧장 다음 고장으로 향하겠습니다.",
    "발걸음을 재촉해 어서 다음 길목으로 나아가겠습니다.",
    "마음을 가다듬고 부지런히 발걸음을 옮기겠습니다.",
]

_ARRIVE_HEAD_RE = re.compile(
    r"^(.+?(?:살펴보겠습니다|들어 볼게요|확인하겠습니다|찾아볼게요|진행할게요|챙겨 보겠습니다|시작해 보겠습니다)\.)\s+(.+)$"
)
_FOCUS_TAIL_RE = re.compile(r"^(.+?[!.\?])\s+(\([^)]+\))$")


def _memo_clause_to_polite(clause: str, seed: str) -> str:
    c = str(clause or "").strip()
    if not c:
        return c
    if c == "길을 재촉한다.":
        return RECHOK_HERO_LINES[idx_for(seed + ":rechok", len(RECHOK_HERO_LINES))]
    c = re.sub(r"\s*\([^)]*(?:설화|의뢰|민담|야사|이야기)\)\s*$", "", c).strip()
    if c.startswith("(") and c.endswith(")"):
        inner = c[1:-1].strip()
        if any(inner.endswith(k) for k, _ in VERB_MEMO_END):
            c = inner
    for nk, rep in NOUN_MEMO_END.items():
        if c.endswith(" " + nk):
            stem = c[:-len(nk)].strip()
            last_tok = stem.split()[-1] if stem else ""
            if nk == "이동":
                return f"{stem} {rep}"
            return f"{stem}{josa(last_tok, '을', '를')} {rep}"
    for vk, vrep in VERB_MEMO_END:
        if c.endswith(vk):
            return c[:-len(vk)] + vrep
    return c


def memo_to_polite(text: str, seed: str) -> str:
    t = str(text or "").strip()
    if not t or t.startswith("("):
        return t
    t = re.sub(r"\s*\([^)]*(?:설화|의뢰|민담|야사|이야기)\)\s*$", "", t).strip()
    m_arr = _ARRIVE_HEAD_RE.match(t)
    if m_arr:
        return f"{m_arr.group(1)} {_memo_clause_to_polite(m_arr.group(2), seed)}".strip()
    m_foc = _FOCUS_TAIL_RE.match(t)
    if m_foc:
        return f"{memo_to_polite(m_foc.group(1), seed)} {_memo_clause_to_polite(m_foc.group(2), seed)}".strip()
    return _memo_clause_to_polite(t, seed)


def apply_glossary(text: str, refs: list, glossary_all: dict, glossary_base: dict) -> tuple[str, list]:
    out_text = text
    out_refs = [g for g in (refs or []) if g in glossary_all and re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", out_text)]
    for g, easy in glossary_base.items():
        pat = r"(?<![가-힣])제자(?!리)" if g == "제자" else r"(?<![가-힣])현무(?!암)" if g == "현무" else rf"(?<![가-힣]){re.escape(g)}"
        if re.search(pat, out_text) and not re.search(rf"{re.escape(g)}[가-힣]{{0,2}}\(", out_text):
            out_text = re.sub(pat, f"{g}({easy})", out_text, count=1)
            if g in glossary_all and g not in out_refs:
                out_refs.append(g)
    return out_text, out_refs


PROMO_INTRO_HERO = [
    "새로 닥친 시험 앞에서도 여태 함께 다져 온 힘을 믿고 한 걸음 더 나아가 보겠습니다.",
    "이번 고비를 함께 넘기면 서로의 믿음이 한층 더 깊어질 거예요. 차분히 살펴보겠습니다.",
    "어려운 청탁이긴 하지만 곁에 계신 덕분에 해낼 용기가 납니다. 제가 먼저 길을 살필게요.",
    "늘 먼저 앞길을 밝혀 주셔서 고맙습니다. 이번 일도 힘과 마음을 모아 풀어 보아요.",
    "고단한 여정 속에서도 또 하나의 매듭을 풀 때가 왔네요. 끝까지 정성껏 함께하겠습니다.",
    "말로만 듣던 난관이 눈앞에 있지만, 우리 행단이라면 충분히 지혜롭게 넘길 수 있어요.",
    "서로의 장점을 믿고 움직이면 아무리 까다로운 일도 막히지 않을 겁니다. 함께 가시지요.",
    "잠시 숨을 고르고 나니 다음 걸음도 분명히 보입니다. 이번 시련도 꼭 잘 풀고 돌아옵시다.",
]

PROMO_INTRO_VARIANTS = [
    {
        "merchant": "부족한 저를 믿고 곁을 지켜 주셔서 늘 고맙습니다. 이번 일도 마음을 다해 돕겠습니다.",
        "eosa": "의로운 뜻이 닿는 곳에 어찌 물러섬이 있겠소. 백성과 법도를 위해 기꺼이 앞장서겠소.",
        "dosa": "허허, 또 재미난 고비가 기다리고 있군! 꽉 막힌 세상 한번 시원하게 뚫어 봅시다.",
    },
    {
        "merchant": "어려운 이웃과 동료를 돕는 길이라면 어디든 마다하지 않겠어요. 함께 살피러 가시지요.",
        "eosa": "나라의 기강과 백성의 안위가 걸린 문제니, 한 치 소홀함 없이 낱낱이 밝혀 보겠소.",
        "dosa": "양반 나리들 체면 차리다 놓친 구석이 보이나 본데, 우리 손으로 통쾌하게 해결해 봅세.",
    },
    {
        "merchant": "작은 힘이나마 보탤 수 있어 다행이에요. 조심스럽지만 성실히 길을 열겠습니다.",
        "eosa": "선비의 도리는 옳은 일 앞에 흔들리지 않는 것이지. 이번 시험도 곧장 헤쳐 나가겠소.",
        "dosa": "바른 길만 걷기엔 세상이 너무 구불구불하잖아? 바람처럼 가볍게 한 번 다녀옵시다!",
    },
]

PROMO_OUTRO_HERO = [
    "함께 정성을 모은 덕분에 큰 고비를 무사히 넘겼어요. 앞으로의 여정도 든든히 부탁드립니다.",
    "어려운 시험을 끝까지 잘 치러 내어 참 기쁩니다. 다음 길목에서도 서로 큰 힘이 되어 주어요.",
    "이렇게 뜻깊은 결실을 맺게 되어 마음이 뿌듯합니다. 더 먼 팔도 길도 함께 걸어가 봅시다.",
    "한 단계 더 깊어진 솜씨와 마음을 곁에서 보니 저까지 힘이 납니다. 고생 많으셨어요.",
    "고단했던 걸음들이 헛되지 않고 아름다운 맺음으로 남았네요. 늘 고맙고 든든합니다.",
    "서로 부족한 곳을 메워 주며 걸어오니 어느새 여기까지 왔군요. 계속 좋은 길 이어 갑시다.",
    "이번 일로 우리 행단의 뜻이 한층 더 맑아진 기분입니다. 앞으로도 변함없이 함께해요.",
    "무사히 매듭을 짓고 나니 앞길이 한결 환해 보입니다. 다음 발걸음도 힘차게 내딛겠습니다.",
]

PROMO_OUTRO_VARIANTS = [
    {
        "merchant": "하늘과 이웃의 도움으로 무사히 해냈습니다. 이 고마움을 더 많은 사람께 베풀며 살겠습니다.",
        "eosa": "이로써 옳은 뜻이 헛되지 않음을 증명했소. 나라와 백성을 위한 발걸음을 늦추지 않겠소.",
        "dosa": "보라고, 역시 마음을 모으면 안 되는 일이 없다니까! 자, 기분 좋게 다음 판으로 가 봅세!",
    },
    {
        "merchant": "제 힘이 작아 늘 조마조마했는데 함께해 주신 덕분이에요. 앞으로도 낮은 곳에서 성실히 뛰겠습니다.",
        "eosa": "공의와 신의를 함께 지켜 낸 귀한 결실이오. 조정과 팔도 백성 앞에 부끄럼 없이 나아갑시다.",
        "dosa": "어깨에 힘 잔뜩 준 훈장님들보다 우리가 백 배 낫지? 이 기세로 천하를 놀라게 해 봅시다!",
    },
]

BOND_TRUST_BASE = [
    "이제는 말하지 않아도 서로의 마음을 알 것 같아요. 앞으로도 든든히 함께 걷겠습니다.",
    "험한 고비마다 서로 손을 잡아 준 덕분에 진정한 동반자가 된 기분입니다.",
    "길 위에서 나눈 크고 작은 이야기들이 우리를 하나로 묶어 주었네요. 멀리까지 함께 가 보아요.",
    "서로의 흠결까지 보듬을 만큼 믿음이 깊어졌습니다. 어떤 팔도 길도 두렵지 않겠어요.",
    "마음을 터놓고 걸으니 무거운 짐도 한결 가벼워집니다. 오래도록 같은 길을 걸어 갑시다.",
    "오랜 동행 끝에 서로를 온전히 믿게 되었군요. 앞으로의 험로도 함께 이겨 내겠습니다.",
]

BOND_TRUST_VARIANTS = [
    {
        "merchant": "저처럼 낮은 처지의 사람 마음까지 깊이 헤아려 주셔서 감사해요. 이 정으로 백성들을 더 따뜻이 도울게요.",
        "eosa": "사사로운 정을 넘어 백성과 나라를 위하는 대의로 맺은 신의니, 이 한 몸 다해 지켜 나가겠소.",
        "dosa": "허허, 격식이나 신분 따위 집어치우고 마음이 통했으면 그만이지! 약한 사람들 도우며 신명 나게 가 봅시다.",
    },
    {
        "merchant": "보잘것없는 저의 손을 끝까지 놓지 않아 주셨으니, 이제 어려운 이웃을 위해 더 부지런히 뛰겠습니다.",
        "eosa": "관직의 무게보다 벗의 믿음이 더 귀하구려. 어지러운 세상을 바로잡는 길에 함께 섰으니 천군만마가 부럽지 않소.",
        "dosa": "높은 양반들 눈치 볼 것 없이 우리 뜻대로 한 번 휩쓸어 봅세. 자네가 곁에 있으니 천하가 만만하구려!",
    },
    {
        "merchant": "혼자였다면 주저앉았을 길을 함께 걸어 여기까지 왔네요. 받은 은혜를 팔도 백성들께 되돌려 드리며 살아요.",
        "eosa": "그대와 뜻을 나누니 조정의 큰일도 능히 헤쳐 나갈 자신감이 솟소. 앞으로도 공도(옳은 길)를 함께 걸읍시다.",
        "dosa": "재물이나 벼슬보다 귀한 벗을 얻었으니 도술 부리는 재미가 배가 되는군! 억울한 백성 눈물이나 닦아 주러 가세.",
    },
    {
        "merchant": "겸손히 배우고 성실히 베풀라는 가르침을 곁에서 몸소 느꼈습니다. 평생 잊지 못할 인연이에요.",
        "eosa": "군자의 사귐은 맑은 물과 같다더니, 오늘 그대와 나눈 믿음이 꼭 그러하오. 백성 살피는 길에 끝까지 함께하오.",
        "dosa": "세상 이치란 게 꼭 책 속에만 있는 게 아니잖소? 자유롭게 바람 타고 날아다니며 통쾌하게 살아 봅시다!",
    },
    {
        "merchant": "작은 정성 하나도 헛되이 여기지 않는 마음을 보며 참 많이 배웠어요. 앞으로 더 낮은 자리에서 묵묵히 돕겠습니다.",
        "eosa": "백성의 한숨을 덜어 주려는 뜻이 서로 같으니 어찌 마음이 통하지 않겠소. 흔들리지 말고 나아갑시다.",
        "dosa": "고리타분한 규율에 갇히지 말고, 옳다 싶으면 곧장 몸부터 움직이는 거야! 자네랑 나면 어디든 걱정 없지.",
    },
    {
        "merchant": "어려울 때마다 먼저 손 내밀어 주신 따뜻한 성품을 본받아, 저도 늘 나누는 사람이 되겠습니다.",
        "eosa": "나라의 근본인 백성을 아끼는 마음이 이리 깊이 맞닿았구려. 먼 훗날까지 떳떳한 이름을 남깁시다.",
        "dosa": "권세 부리는 자들 콧대 꺾고 힘없는 서민들 웃게 만드는 데 이만한 짝이 또 있을까! 마음껏 누벼 보세!",
    },
]

PROMO_COMP_WISE = {
    "yu": [
        "혼자 앞장서기보다 서로의 뜻을 존중하며 예를 지킬 때 비로소 큰 길이 열리는 법이오.",
        "글과 이치도 결국 사람 사이의 신의에서 비롯되는 법, 오늘 그 참뜻을 다시금 새기오.",
        "옛 성현의 말씀처럼 서로 도우며 마음을 닦으니 험한 고갯길도 바른길로 이어지누나.",
        "한 사람의 지혜보다 여러 마음이 어우러진 공론이 훨씬 깊고 단단하다는 걸 새삼 느끼오.",
    ],
    "bul": [
        "작은 인연 하나도 가벼이 넘기지 않고 보듬을 때, 온 누리에 자비의 빛이 스미는 법이지요.",
        "남을 위하는 마음이 곧 나를 살리는 길이라 했소. 오늘의 공덕이 먼 길의 등불이 될 게요.",
        "번잡한 욕심을 내려놓고 서로를 가엾이 여기니, 발걸음마다 맑은 바람이 일구려.",
        "한 송이 연꽃이 진흙 속에서도 맑게 피어나듯, 여럿이 모인 정성이 세상을 밝히오.",
    ],
    "seon": [
        "산천의 기맥도 서로 어우러져 흘러야 탈이 없듯, 사람 사이의 믿음 또한 막힘없이 흘러야 하오.",
        "억지로 부리는 재주보다 자연의 결을 따르며 마음을 나누는 것이 진정한 도리의 시작이오.",
        "맑은 기운은 혼자 독차지할 때 시들고, 함께 나눌 때 오히려 커지는 법이라오.",
        "바람과 구름이 때를 맞춰 만나듯, 우리 인연도 이 땅의 기운을 타고 더 넓게 뻗어 가리다.",
    ],
    "none": [
        "누구 혼자 잘나서 되는 일이 아니라, 곁에서 묵묵히 손발을 맞추는 정이 가장 큰 힘이오.",
        "서로 믿고 등을 맡길 수 있는 동행이 있으니 어떤 먼 길도 웃으며 걸을 수 있구려.",
        "작은 정성과 땀방울이 모이면 튼튼한 다리가 되어 어떤 험난한 강도 건너게 해 주는 법이지.",
        "세상살이가 퍽퍽해도 이렇게 마음 맞는 벗과 나아가니 발걸음이 가볍기만 하오.",
    ],
}

PROMO_COMP_CONGRATS = [
    "뜻깊은 결실이오. 앞으로도 서로 도우며 팔도를 누벼 봅시다.",
    "참으로 장하오. 그간의 노고가 한층 깊은 실력으로 영글었구려.",
    "축하하오! 이제 더 험한 길에서도 흔들림 없이 앞장설 수 있겠소.",
    "오랜 정성이 빛을 보았구려. 앞으로도 든든히 곁을 지켜 주시오.",
    "고생 많았소. 오늘의 배움을 발판 삼아 더 넓은 세상으로 나아갑시다.",
    "기쁜 날이오. 이 마음 변치 않고 끝까지 함께 길을 걸어갑시다.",
    "그대 솜씨와 진심이 이제야 제대로 드러났구려. 참으로 반갑소.",
    "훌륭히 매듭지었소. 다음 고을에서도 그대 활약을 기대하겠소.",
]

PROP_SCENES = [
    "돌담 위 햇살 아래, 누군가 고마운 마음을 담아 남긴 작은 흔적이 따뜻하게 놓여 있다.",
    "툇마루 한켠에 정성스레 포갠 보자기와 말없는 감사의 표시가 고요히 남겨져 있다.",
    "방문 앞 섬돌 위에서 서툴지만 진심이 묻어나는 작은 답례품이 반갑게 눈에 띈다.",
    "마당 고목 아래 평상 위에, 이웃이 조용히 두고 간 정갈한 감사의 징표가 놓여 있다.",
    "길목 정자 난간 옆에, 먼 길 떠나는 발걸음을 축복하는 작고 소중한 선물이 기다린다.",
    "우물가 다듬잇돌 한쪽에 누군가의 고마움을 전하는 단정한 흔적이 조용히 놓여 있다.",
    "서원 툇마루 끝자락에 따뜻한 정을 담은 작은 답례 물건이 곱게 놓여 있다.",
    "장터 모퉁이 평상 위에, 말없이 건네진 감사의 마음이 작은 물건으로 남아 있다.",
]

PROP_NOTES = [
    "(말없이 남은 감사) 어려울 때 기꺼이 내밀어 준 손길에 대한 조용한 보답이다.",
    "(따뜻한 답례) 화려하진 않아도 고마운 마음이 오롯이 담긴 소중한 징표다.",
    "(이웃의 정성) 한마디 말보다 깊이 스며드는 고마움의 흔적이다.",
    "(작은 보답) 여정을 함께 밝혀 준 은혜를 잊지 않겠다는 뜻이 담겼다.",
]

STEP_CLUE_LINES = [
    "{place} 주변 사정을 두루 살피며 필요한 실마리를 모았습니다. 다음 목적지로 향해 볼게요.",
    "{place}에서 만난 분들 말씀이 큰 도움이 되었어요. 곧장 다음 행선지로 출발하겠습니다.",
    "{place} 일대를 차근차근 둘러보며 단서를 확인했어요. 이어지는 길도 부지런히 가 보겠습니다.",
    "다행히 {place}에서 알맞은 흔적을 찾았습니다. 지체하지 않고 다음 고을로 이동할게요.",
    "{place}의 풍경과 사람들 이야기 속에서 실마리를 얻었어요. 다음 곳에서 매듭을 지어 봅시다.",
    "{place}까지 와서 확인한 덕분에 앞길이 또렷해졌습니다. 계속 발걸음을 옮기겠습니다.",
    "{place}에서 필요한 이야기를 빠짐없이 챙겼습니다. 이제 다음 곳으로 나아갈게요.",
    "{place}의 자취를 꼼꼼히 살피고 기록해 두었어요. 서둘러 다음 길목으로 향해 보겠습니다.",
]

ARRIVE_LINES = [
    "{place} 어귀에 도착했어요. 주변의 풍습과 단서를 차근히 살펴보겠습니다.",
    "드디어 {place}에 다다랐네요. 마을 분들 이야기를 먼저 들어 볼게요.",
    "{place}의 정취가 느껴지는군요. 이곳에서 해야 할 일을 천천히 확인하겠습니다.",
    "발길을 재촉해 {place}에 왔습니다. 주변을 둘러보며 실마리를 찾아볼게요.",
    "{place} 앞에 섰습니다. 헛걸음이 되지 않도록 정성껏 살펴보겠습니다.",
    "{place}에 무사히 닿았네요. 바람과 물결을 살피며 차근차근 진행할게요.",
    "어느새 {place}입니다. 이곳에 전해지는 이야기부터 자세히 챙겨 보겠습니다.",
    "{place} 마당에 발을 디뎠어요. 반가운 마음으로 맡은 일을 시작해 보겠습니다.",
]

FOCUS_LINES = [
    "마음을 차분히 가다듬고 정성껏 솜씨를 발휘해 보겠습니다!",
    "지금까지 익힌 요령을 떠올려 한 번 멋지게 해내 볼게요!",
    "조급해하지 말고 순서대로 정확하게 맞춰 보겠습니다.",
    "주변 사람들의 기대에 어긋나지 않게 최선을 다해 볼게요!",
    "숨을 고르고 손끝에 집중하면 충분히 해낼 수 있어요.",
    "차근차근 살피다 보면 분명 좋은 결과가 따를 겁니다!",
    "이제 직접 부딪혀 보며 지혜를 겨뤄 볼 차례네요.",
    "흔들리지 않는 마음으로 끝까지 야무지게 마무리하겠습니다!",
]

FOLLOW_UP_NPC = [
    "사연을 꺼내는 눈빛에 오랜 정성과 진심이 묻어난다.",
    "이야기를 들려주며 곁에 있던 소품 쪽으로 시선을 돌린다.",
    "그간의 사정을 조곤조곤 풀어놓으며 고개를 끄덕인다.",
    "따뜻한 웃음과 함께 꼭 필요한 실마리를 슬며시 건넨다.",
    "고을의 오랜 풍습을 자랑하듯 신이 나서 손짓을 보탠다.",
    "진심 어린 부탁을 전하며 기대에 찬 표정으로 답을 기다린다.",
]

IDIOM_INTROS = [
    "옛말에 담긴 지혜가 이렇게 실감 날 줄은 몰랐어요! 직접 겪어 보며 참뜻을 배워 보겠습니다.",
    "말로만 듣던 고사의 가르침을 현장에서 만날 수 있겠군요. 차근차근 새겨 보겠습니다!",
    "짧은 한 마디 속에 이렇게 깊은 뜻이 담겨 있었군요. 몸소 부딪히며 느껴 볼게요.",
    "재미있으면서도 오래 기억에 남을 이야기네요. 어서 가서 사람들과 함께 풀어 보아요!",
]

IDIOM_OUTROS_NPC = [
    "이제 옛 성현의 말씀이 어떤 뜻인지 마음으로 깊이 와닿았구려. 오래 간직하시오.",
    "직접 겪고 나니 말의 무게가 다르게 느껴지지 않소? 참으로 값진 배움이었소.",
    "오늘 깨달은 지혜가 먼 길 가는 동안 든든한 길잡이가 되어 줄 걸세.",
    "그대의 맑은 마음 덕분에 옛이야기가 오늘에 되살아난 듯하구려.",
]

IDIOM_OUTROS_HERO = [
    "겪어 보니 책으로 읽을 때보다 훨씬 깊고 선명하게 마음에 남아요. 고맙습니다!",
    "이야기 속에 녹아 있던 지혜를 배워서 오늘 발걸음이 한결 가벼워졌어요.",
    "작은 일 속에서도 큰 깨달음을 얻었네요. 앞으로 살아가며 꼭 되새기겠습니다.",
    "사람들과 부대끼며 배운 뜻이라 평생 잊히지 않을 것 같아요!",
]

LORE_INTRO_HERO = [
    "오래전부터 전해진 고장의 사연을 가볍게 지나칠 수 없지요. 차근차근 발자취를 따라가 보겠습니다!",
    "선조들의 숨결이 담긴 이야기군요. 현장을 직접 둘러보며 참뜻을 새겨 보겠습니다.",
    "말로만 전해지던 전설의 실마리를 찾아 직접 발로 뛰어 보겠습니다!",
    "고장에 깊이 뿌리내린 옛이야기네요. 사람들의 마음을 헤아리며 조심스레 살펴보겠습니다.",
    "오랜 세월을 건너온 이야기라 더욱 각별하게 다가옵니다. 성실히 따라가 볼게요!",
    "옛사람들의 염원과 지혜가 깃든 자취를 놓치지 않고 하나씩 확인하겠습니다.",
]

LORE_INTRO_VARIANTS = [
    {
        "merchant": "부족한 소견이나마 고장의 귀한 내력을 어루만지는 마음으로 정성껏 살피겠습니다.",
        "eosa": "고장의 오랜 자취와 백성의 기억을 살피는 일 또한 선비의 도리요. 곧장 가 보겠소.",
        "dosa": "허허, 세월 속에 숨은 신비한 이야기라니 구미가 당기는군! 바람처럼 한 번 둘러봅시다.",
    },
    {
        "merchant": "마을 분들 말씀을 소중히 받들어, 잊혀 가던 이야기를 조심스레 이어 가 보겠습니다.",
        "eosa": "나라의 터전을 지탱해 온 고장의 이야기를 헛되이 하지 않도록 꼼꼼히 기록하겠소.",
        "dosa": "점잖은 선비들 책상머리엔 없는 살아 있는 옛이야기네! 당장 현장으로 뛰어가 보세.",
    },
]

RECRUIT_OUTRO_SCENES = [
    "이야기를 마친 뒤 툇마루 한켠에, 누군가 조용히 남긴 작은 감사의 흔적이 놓여 있다.",
    "헤어질 무렵 길가 돌담 위에, 이웃이 정성스레 포갠 작은 답례품이 반갑게 눈에 띈다.",
    "걸음을 옮기려는 찰나, 마당 평상 위에서 말없는 고마움이 담긴 작은 징표를 발견한다.",
    "발길을 돌리기 전, 문설주 옆 작은 소반 위에 따뜻한 인사가 담긴 답례가 남겨져 있다.",
    "이웃의 미소가 채 가시기 전, 돌계단 위에서 정갈하게 접은 작은 보답이 시선을 끈다.",
    "마을 어귀 정자 아래에, 여정의 평안을 비는 소박한 감사의 표시가 고요히 놓여 있다.",
]

LORE_GATE_STEPS = [
    "이 유산은 범상치 않은 내력을 품고 있소. 먼저 그대의 마음가짐과 준비를 보여 주시오.",
    "함부로 닿을 수 없는 귀한 자취라오. 진심으로 고장의 뜻을 헤아릴 줄 아는지 살피겠소.",
    "오랜 세월 지켜 온 보물이니만큼, 올바른 뜻을 품은 이에게만 길을 열어 줄 수 있소.",
    "전설의 무게를 감당할 준비가 되었는지 먼저 시험해 보아야겠소. 각오를 들려주시오.",
    "겉만 스치고 지나갈 나그네에겐 이 문이 열리지 않소. 깊은 성의를 보여 주시오.",
    "이 자리는 고을의 자부심이 서린 곳이라오. 지혜와 품격을 먼저 증명해 보이시오.",
]

V12_OUTRO_SCENES = [
    "쉼터 돌 위에, 누군가 고마운 마음을 담아 남긴 작은 쪽지와 들꽃이 놓여 있다. (정성스럽게 접은 작은 감사 쪽지와 들꽃)",
    "마을 정자 난간 아래, 고을 어르신이 곱게 묶어 둔 들꽃 다발과 편지가 따뜻하게 놓여 있다. (고마운 인사가 적힌 한지 쪽지)",
    "어귀 장승 옆 평상에, 반가운 손님께 건네는 소박한 다과 보자기가 놓여 있다. (따뜻한 정을 담은 작은 답례 꾸러미)",
    "마당 툇마루 끝자락에, 아이들이 꺾어 온 계절 풀꽃과 정성 어린 메모가 가지런히 놓여 있다. (서툰 글씨로 적힌 감사 인사)",
    "우물가 돌턱 위에, 이웃이 조용히 두고 간 작은 복주머니와 향긋한 찻잎이 눈에 띈다. (고마움을 담은 작은 선물)",
    "고을 성문 쉼터 돌상 위에, 맑은 대동강물 같은 정이 담긴 작은 답례품이 놓여 있다. (소박하지만 잊지 못할 이웃의 마음)",
]

PROMO_GUARD_LINES = [
    "이 땅의 평범한 사람들이 서로 손잡고 웃으며 살아갈 수 있도록, 나는 언제든 이 곁을 지키겠소!",
    "고된 삶을 버텨 내는 이웃들이 한숨 대신 미소를 지을 수 있게, 앞으로도 발벗고 나서겠소.",
    "이름 없는 백성들의 하루가 평안해야 세상도 바르게 서는 법! 변함없이 앞장서겠소.",
    "누군가 어렵고 막막할 때 가장 먼저 믿고 기댈 수 있는 든든한 울타리가 되어 주겠소!",
    "함께 걷는 이 길이 곧 우리 고을과 백성을 살리는 길이라 믿고 끝까지 힘을 보태겠소.",
    "어느 곳을 가든 힘없는 이들의 편에 서서 작은 온기라도 더 전하는 사람이 되겠소!",
]


def build_updated_help() -> list:
    return [
        {
            "id": "help_move",
            "title": "이동·지도·장마 통제",
            "text": "지도에서 목적지를 오른쪽 클릭하면 지형 마스크 위 최단 길로 걸어갑니다(왼쪽 클릭은 미리 보기). 산길 ×0.65·뱃길 ×0.85이며 밤·비·눈에는 느려집니다. 역참 쾌속 이동이나 나루터 뱃길로 다른 권역과 섬을 오가며, 장마·홍수 때는 일부 나루가 일시 통제될 수 있습니다.",
        },
        {
            "id": "help_survival",
            "title": "야영·피로·포만·신선도",
            "text": "걷거나 싸우면 피로가 쌓이고 70이 넘으면 휴식이 필요합니다. [야영]을 누르면 배낭의 음식을 골라 먹고, 휴식·풍류 공연·선도 명상·행장 손질·모닥불 화로 중 밤 활동을 고를 수 있습니다. 신선 식품은 노드를 지날 때마다 5%씩 신선도가 떨어져 0%가 되면 상합니다.",
        },
        {
            "id": "help_trade",
            "title": "장터·무역·5일장",
            "text": "특산물은 원산지에서 기준가 ×0.72에 사서 권역 거리에 따라 더 비싸게 팝니다. 5일장 물량과 시세가 오르내리며, 같은 장터에 연달아 팔면 값이 깎이니 여러 곳에 나눠 파세요. 무역 의뢰(×1.8)와 밑천 없는 보부상 위탁(운임 30%)도 활용하세요.",
        },
        {
            "id": "help_craft",
            "title": "제작·대장간·모작 단조",
            "text": "비전서가 있으면 요리·탕약·장비를 만들 수 있고, 곡물 섬은 [제작 → 섬 풀기]로 10말로 나눕니다. 장비 개량(+1~+3)과 4·5등급 전설 장비를 본뜬 [모작 24종] 단조는 대장간에서만 가능하며(야외 단조 불가), 명장 공방에서는 재료 절감·대성공 보너스를 얻습니다.",
        },
        {
            "id": "help_heritage",
            "title": "유산 답사·도감 패시브·로어 해금",
            "text": "유산을 답사하면 [쓰기]·[기증](궁궐 ×1.5)·[매각] 중 하나를 고릅니다. 도감 누적 수량·6대 분류 수집·《답사록》 권수에 따라 상시 패시브가 쌓입니다. 전설로 잠긴 유산도 대체 조건(지식·특별 명소 방문·선행 유산)으로 열 수 있고, 탐험 의뢰 완료 시 숨은 '?' 단서를 얻습니다.",
        },
        {
            "id": "help_battle",
            "title": "전투(CTB)·2단 메뉴·스킬 슬롯",
            "text": "속도가 빠를수록 행동 차례가 빨리 돌아옵니다. 전투 창은 [기본기·기술·동료 협공·물품·특수 행동] 2단 메뉴로 정돈되어 있으며, 주인공은 1AP 기본기 1개 고정 + 액티브 3슬롯(Rank 4에 4슬롯) + 장착 패시브 3슬롯 + 편성 동료당 선택한 1스킬로 싸웁니다.",
        },
        {
            "id": "help_rank",
            "title": "신분 승급·도 명성·퀘스트 제한",
            "text": "명성이 쌓이면 관아 승급 심사로 신분 Rank가 오릅니다(1~5). 의뢰는 권역당 최대 3건·전국 최대 6건까지 동시에 진행할 수 있고(필수·인연·엔딩후 등 제외), 소문으로 한 번 열린 의뢰는 영구 해금되며 포기 시 처음부터 다시 진행됩니다.",
        },
        {
            "id": "help_companion",
            "title": "동료·친밀도 승급·인연 각성",
            "text": "동료 승급에는 등급에 맞는 친밀도(20/40/60/85)와 승급 의뢰가 필요합니다. 친밀도는 50에서 한 번 멈추며, 동료 전용 [인연 의뢰]를 마치면 상한 100 해방(+25)·전용 유물 상시 버프·핵심 동료 각성 기술이 열립니다. 야영·주막에서 선물(10종, 취향 ×1.5)로 친밀도를 높일 수 있습니다.",
        },
        {
            "id": "help_knowledge",
            "title": "8대 지식·동료 합산·팔도 강론",
            "text": "지식은 학식(유·불·선)·예술(예)·생활(사·농·공·상)의 8종입니다. 동료의 지식 경험치는 주인공에게 100% 누적 가산됩니다. 예(藝)는 친밀도(+8%/랭크)·공연을, 농5 패시브는 식량 50% 절약·포만 +35%를 줍니다. 향교·사찰·명상·병영은 권역마다 기초·심화 2회 강론으로 제한됩니다(총 136강).",
        },
        {
            "id": "help_save",
            "title": "저장·체크포인트",
            "text": "여정 기록(저장)은 대도시·촌락·역참을 가리지 않고 주막(객주) 시설이 있는 모든 거점 안에서 할 수 있으며, 숙박 시 자동 체크포인트가 남습니다. 전투에서 쓰러지면 가까운 주막으로 옮겨지고 잃는 것은 시간뿐입니다.",
        },
    ]


def build_companion_banters(companions: list, existing_banter: list, node_names: dict, node_regions: dict) -> list:
    have = {b["companion"] for b in existing_banter}
    out = list(existing_banter)

    templates_by_family = {
        "yu": [
            "모닥불 앞에서 {item}{j_eul} 펼치니, {place}의 옛 선현들이 남긴 글귀가 절로 떠오르오.",
            "{role_ko} 도리를 잊지 않으려 오늘도 하루 걸음을 돌아보오. 곁에 있는 {item}{j_ga} 참 든든하구려.",
            "{place} 바람을 맞으며 {item}{j_eul} 다듬으니, 백성 살피는 길의 마음가짐이 한결 또렷해지오.",
        ],
        "bul": [
            "산들바람에 마음을 씻고 {item}{j_eul} 어루만지니, {place}의 모든 인연이 한결 맑아지는 듯하오.",
            "먼 길 끝에 모닥불을 쬐며 {item}{j_eul} 살피오. 작은 정성도 쌓이면 큰 자비가 되는 법이지.",
            "{place} 밤하늘 아래서 잠시 숨을 고르니, 길 위의 고단함도 이내 잔잔한 공덕으로 스미누나.",
        ],
        "seon": [
            "{place} 밤공기에 산천의 기운이 실려 있구려. {item}{j_eul} 꺼내 기맥을 가다듬어 볼까 하오.",
            "허허, 모닥불 불꽃 사이로 세상 이치가 흔들리네. {item}{j_ga} 손에서 맑은 기운을 내는군.",
            "{place} 물줄기와 별빛이 예사롭지 않소. {item}{j_wa} 함께라면 험한 밤길도 거뜬할 터!",
        ],
        "none": [
            "오늘 여정도 수고 많았소. 모닥불 옆에서 {item}{j_eul} 손질해 두면 내일 발걸음이 한결 가벼울 게요.",
            "{place} 쪽 풍물이 제법 낯익구려. {item}{j_ga} 곁에 있으니 내일 길도 걱정 없이 나서 보자고.",
            "고단할 땐 따뜻한 불 쬐며 쉬는 게 최고지. 나도 {item}{j_eul} 점검해 둘 테니 푹 쉬시오.",
        ],
    }

    role_labels = {
        "attacker": "전위",
        "tank": "방패",
        "healer": "치료",
        "support": "보좌",
    }

    next_num = len(existing_banter) + 1
    for idx, c in enumerate(companions):
        cid = c["id"]
        if cid in have:
            continue
        name = c["name"]
        fam = c.get("family", "none")
        if fam not in templates_by_family:
            fam = "none"
        item = c.get("signature_item") or "행장 꾸러미"
        route = (c.get("recruit") or {}).get("route") or []
        home_node = route[0] if route else ""
        place = node_names.get(home_node, "이 고장")
        reg = node_regions.get(home_node, "*")
        pool = templates_by_family[fam]
        tpl = pool[idx % len(pool)]
        txt = tpl.format(
            name=name,
            item=item,
            place=place,
            role_ko=role_labels.get(c.get("role", "support"), "동행"),
            j_eul=josa(item, "을", "를"),
            j_ga=josa(item, "이", "가"),
            j_wa=josa(item, "과", "와"),
        )
        txt = fix_particles(txt)
        out.append({
            "id": f"bn_{next_num:03d}_{cid}",
            "companion": cid,
            "trigger": "camp",
            "regions": [reg] if reg.startswith("MAP_") else ["*"],
            "nodes": [],
            "text": txt,
        })
        next_num += 1
    return out


def polish_line_obj(
    ln: dict,
    key: str,
    part: str,
    lidx: int,
    node_names: dict,
    comp_names: dict,
    glossary_all: dict,
    glossary_base: dict,
    comp_family: str,
    bg_name: str,
) -> dict:
    if not isinstance(ln, dict):
        return ln
    who = str(ln.get("who", ""))
    t = str(ln.get("text", "")).strip()
    hv = None

    seed = f"{key}:{part}:{lidx}"

    # 1. 기계적 대량 반복 패턴 교정 + hero_variants 부여
    if "함께 걸어온 시간 속에서 정말 많은 것을 배웠어요" in t:
        k = idx_for(seed, len(PROMO_INTRO_HERO))
        if part == "outro":
            t = PROMO_OUTRO_HERO[k]
            hv = dict(PROMO_OUTRO_VARIANTS[k % len(PROMO_OUTRO_VARIANTS)])
        else:
            t = PROMO_INTRO_HERO[k]
            hv = dict(PROMO_INTRO_VARIANTS[k % len(PROMO_INTRO_VARIANTS)])

    elif "이제 서로를 온전히 믿고 더 먼 길도 함께 나아갈 수 있겠습니다" in t:
        k = idx_for(seed, len(BOND_TRUST_BASE))
        t = BOND_TRUST_BASE[k]
        hv = dict(BOND_TRUST_VARIANTS[k % len(BOND_TRUST_VARIANTS)])

    elif "혼자만의 힘이 아니라 서로를 아끼는 작은 마음이 모일 때" in t:
        pool = PROMO_COMP_WISE.get(comp_family, PROMO_COMP_WISE["none"])
        t = pool[idx_for(seed, len(pool))]

    elif "축하하오. 앞으로도 잘 부탁하오." == t:
        t = PROMO_COMP_CONGRATS[idx_for(seed, len(PROMO_COMP_CONGRATS))]

    elif t == "주변 돌담이나 툇마루 위에, 누군가 남긴 작고 따뜻한 감사의 흔적이 놓여 있다.":
        t = PROP_SCENES[idx_for(seed, len(PROP_SCENES))]

    elif t.startswith("(말없이 놓인 소품) 어려울 때 손을 내밀어 준 마음에 대한 조용한 보답"):
        t = PROP_NOTES[idx_for(seed, len(PROP_NOTES))]

    elif t.endswith("에서 단서를 확인했습니다. 계속 나아가 봅시다."):
        place = t[:-len("에서 단서를 확인했습니다. 계속 나아가 봅시다.")].strip() or bg_name
        t = STEP_CLUE_LINES[idx_for(seed, len(STEP_CLUE_LINES))].format(place=place)

    elif "에 닿았다. " in t and who == "hero":
        place, rest = t.split("에 닿았다. ", 1)
        arr = ARRIVE_LINES[idx_for(seed, len(ARRIVE_LINES))].format(place=place.strip())
        rest = strip_meta_words(replace_raw_ids(rest, node_names, comp_names))
        rest = _memo_clause_to_polite(rest, seed) if rest else ""
        t = f"{arr} {rest}".strip() if rest else arr

    elif t.startswith("집중해서 해 보자!"):
        rest = strip_meta_words(t[len("집중해서 해 보자!"):].strip())
        foc = FOCUS_LINES[idx_for(seed, len(FOCUS_LINES))]
        rest = _memo_clause_to_polite(rest, seed) if rest else ""
        t = f"{foc} {rest}".strip() if rest else foc

    elif t == "사자성어에 담긴 뜻이 이렇게 재미있고 가슴 뭉클하네요! 직접 겪어 보며 뜻을 확실히 익혀 볼게요!":
        t = IDIOM_INTROS[idx_for(seed, len(IDIOM_INTROS))]
    elif t == "이제 그 사자성어의 참뜻을 마음으로 이해했구려! 잊지 말고 오래 간직하시오.":
        t = IDIOM_OUTROS_NPC[idx_for(seed, len(IDIOM_OUTROS_NPC))]
    elif t == "이야기와 함께 배워서 머릿속에도 마음속에도 쏙 남았어요!":
        t = IDIOM_OUTROS_HERO[idx_for(seed, len(IDIOM_OUTROS_HERO))]

    elif t == "오래된 이야기 속에 담긴 사람들의 마음을 놓치지 않고 잘 새길게요. 한 걸음씩 차근차근 따라가 보겠습니다!":
        k = idx_for(seed, len(LORE_INTRO_HERO))
        t = LORE_INTRO_HERO[k]
        hv = dict(LORE_INTRO_VARIANTS[k % len(LORE_INTRO_VARIANTS)])
    elif t == "이야기를 마친 뒤 길가나 마당 한쪽에서, 누군가 조용히 남긴 작은 감사의 흔적이 눈에 띈다.":
        t = RECRUIT_OUTRO_SCENES[idx_for(seed, len(RECRUIT_OUTRO_SCENES))]
    elif t == "이 유산은 아무에게나 모습을 보이지 않소. 그대의 마음가짐을 보여 주시오.":
        t = LORE_GATE_STEPS[idx_for(seed, len(LORE_GATE_STEPS))]
    elif t.startswith("쉼터 돌 위에, 누군가 고마운 마음을 담아 남긴 작은 쪽지와 들꽃이 놓여 있다."):
        t = V12_OUTRO_SCENES[idx_for(seed, len(V12_OUTRO_SCENES))]
    elif t == "이 땅의 평범한 사람들이 서로 손잡고 웃으며 살아갈 수 있도록, 나는 언제든 이 곁을 지키겠소!":
        t = PROMO_GUARD_LINES[idx_for(seed, len(PROMO_GUARD_LINES))]

    # 주인공 구 하오체 → 해요체 정리
    elif who.split("@")[0] == "hero":
        m_go = re.match(r"^\(([^)]+)\)\s*고맙소\.\s*(.+?)(?:으)?로 가 보겠소\.$", t)
        if m_go:
            ctx, dest = m_go.group(1), replace_raw_ids(m_go.group(2), node_names, comp_names).strip()
            go_pool = [
                f"({ctx}) 고맙습니다. 바로 {dest} 쪽으로 발걸음을 옮겨 볼게요.",
                f"({ctx}) 일러 주셔서 감사해요. 곧장 {dest}{josa(dest, '으로', '로')} 가 보겠습니다.",
                f"({ctx}) 귀한 소식 고맙습니다. 서둘러 {dest} 일대를 살펴볼게요.",
                f"({ctx}) 큰 도움이 되었어요! 지금 바로 {dest}{josa(dest, '으로', '로')} 떠나겠습니다.",
            ]
            t = go_pool[idx_for(seed, len(go_pool))]
        elif t == "어떻게 도우면 좋겠소?":
            help_pool = [
                "제가 어떻게 거들어 드리면 될까요?",
                "어떤 일부터 손을 보태면 좋을지 말씀해 주세요.",
                "마음 놓고 맡기세요. 무엇을 도와드리면 될까요?",
                "힘닿는 데까지 함께하겠습니다. 어떻게 움직일까요?",
            ]
            t = help_pool[idx_for(seed, len(help_pool))]
        elif t.endswith(", 함께 팔도를 누빕시다."):
            cname = t[:-len(", 함께 팔도를 누빕시다.")].strip()
            join_pool = [
                f"{cname}님과 함께 팔도를 두루 다니며 큰 뜻을 이뤄 보겠습니다.",
                f"{cname}님, 이제 든든한 한 팀으로 팔도 길에 나서 보아요!",
                f"{cname}님께서 함께해 주시니 앞길이 두렵지 않네요. 잘 부탁드립니다.",
                f"{cname}님의 지혜를 배워 가며 팔도를 함께 누벼 보겠습니다!",
            ]
            t = join_pool[idx_for(seed, len(join_pool))]

    # 공통 정제: 원시 ID 치환 · 메타어 제거 · 조사 교정 · 주인공 원문 메모 공손체 변환
    t = replace_raw_ids(t, node_names, comp_names)
    t = strip_meta_words(t)
    t = fix_particles(t)
    if who.split("@")[0] == "hero":
        t = memo_to_polite(t, seed)
        t = fix_particles(t)

    if hv:
        clean_hv = {}
        for vk, vt in hv.items():
            vt2 = fix_particles(strip_meta_words(replace_raw_ids(vt, node_names, comp_names)))
            vt2, _ = apply_glossary(vt2, [], glossary_all, glossary_base)
            clean_hv[vk] = vt2
        ln["hero_variants"] = clean_hv

    # follow_up 정제 및 V12 반복 지문 분산
    rc = ln.get("reaction")
    if isinstance(rc, dict) and rc.get("follow_up"):
        fu = str(rc["follow_up"])
        if fu.endswith(" 정겨운 표정으로 사연을 들려준다."):
            prefix = fix_particles(fu[:-len(" 정겨운 표정으로 사연을 들려준다.")].strip())
            # 끝에 붙은 잘못된 이/가 보정
            if prefix.endswith("가") and not prefix.endswith(("누군가", "우물가", "바닷가")):
                stem = prefix[:-1]
                if has_batchim(stem[-1]):
                    prefix = stem + "이"
            fu = f"{prefix} {FOLLOW_UP_NPC[idx_for(seed + ':fu', len(FOLLOW_UP_NPC))]}"
        fu = fix_particles(strip_meta_words(replace_raw_ids(fu, node_names, comp_names)))
        rc["follow_up"] = fu

    # 확장 줄(키 3개 이상)인 경우 쉬운 말 사전 자동 풀이 보강
    if set(ln) - {"who", "text"}:
        t, refs = apply_glossary(t, ln.get("glossary_refs") or [], glossary_all, glossary_base)
        if refs:
            ln["glossary_refs"] = refs
        elif "glossary_refs" in ln:
            ln.pop("glossary_refs", None)

    ln["text"] = t
    return ln


def main():
    reg_doc = load("regions.json")
    st_doc = load("24_story.json")
    ev_doc = load("20_events.json")
    tut_doc = load("23_tutorial.json")
    rd_doc = load("27_road_events.json")
    cp_doc = load("13_companions.json")

    node_names = {n["id"]: n["name"] for n in reg_doc.get("nodes", [])}
    node_regions = {n["id"]: n["region"] for n in reg_doc.get("nodes", [])}
    comp_list = cp_doc.get("companions", [])
    comp_names = {c["id"]: c["name"] for c in comp_list}
    comp_fam = {c["id"]: c.get("family", "none") for c in comp_list}

    rules_path = SRC / "story" / "dialogue_rules.json"
    glossary_base = (
        json.loads(rules_path.read_text(encoding="utf-8"))["language_rules"]["hanja_to_easy_korean"]
        if rules_path.exists()
        else {}
    )
    glossary_all = st_doc.setdefault("glossary", {})
    for g, easy in glossary_base.items():
        glossary_all.setdefault(g, easy)

    # ------------------------------------------------------------
    # 1. 24_story.json 서사 정제 및 반복 다양화
    # ------------------------------------------------------------
    narratives = st_doc.get("narratives", {})
    lines_polished = 0
    hv_added = 0
    for key, nv in narratives.items():
        # 동료 승급/인연 퀘스트의 동료 계열 파악
        fam = "none"
        qid = key[6:] if key.startswith("quest:") else key
        for cid, cf in comp_fam.items():
            if qid == f"promo_{cid}" or qid.startswith(f"promo_{cid}_") or qid == f"q_bond_{cid}" or qid == f"q_{cid}":
                fam = cf
                break

        def polish_scene(sc, p_lbl):
            nonlocal lines_polished, hv_added
            if not isinstance(sc, dict):
                return
            bg_name = node_names.get(str(sc.get("bg", "")), "이 고을")
            for i, ln in enumerate(sc.get("lines", [])):
                polish_line_obj(ln, key, p_lbl, i, node_names, comp_names, glossary_all, glossary_base, fam, bg_name)
                lines_polished += 1
                if isinstance(ln, dict) and ln.get("hero_variants"):
                    hv_added += 1
            for sk in ("minigame_dialogue", "battle_dialogue", "deliver_dialogue"):
                blk = sc.get(sk)
                if isinstance(blk, dict):
                    for sp, sls in blk.items():
                        for i, ln in enumerate(sls or []):
                            polish_line_obj(ln, key, f"{p_lbl}.{sk}.{sp}", i, node_names, comp_names, glossary_all, glossary_base, fam, bg_name)
                            lines_polished += 1

        for part in ("intro", "outro"):
            polish_scene(nv.get(part), part)
        for si, st in enumerate(nv.get("steps", [])):
            polish_scene(st, f"steps[{si}]")
        for sk in ("minigame_dialogue", "battle_dialogue", "deliver_dialogue"):
            blk = nv.get(sk)
            if isinstance(blk, dict):
                for sp, sls in blk.items():
                    for i, ln in enumerate(sls or []):
                        polish_line_obj(ln, key, f"{sk}.{sp}", i, node_names, comp_names, glossary_all, glossary_base, fam, "이 고을")
                        lines_polished += 1

    # ------------------------------------------------------------
    # 1b. mg_variants 퀴즈 문항의 미결정 조사 이(가)/을(를) 정리
    # ------------------------------------------------------------
    for mv in (st_doc.get("mg_variants") or {}).values():
        if not isinstance(mv, dict):
            continue
        for bk in (mv.get("params") or {}).get("bank", []):
            if isinstance(bk, dict) and isinstance(bk.get("q"), str):
                bk["q"] = fix_particles(bk["q"])

    # ------------------------------------------------------------
    # 2. 20_events.json 이벤트·시나리오 원시 ID/조사/메타어 정제
    # ------------------------------------------------------------
    def polish_event_block(obj, src_key):
        if isinstance(obj, dict):
            if "text" in obj and isinstance(obj["text"], str):
                if "who" in obj:
                    polish_line_obj(obj, src_key, "dlg", 0, node_names, comp_names, glossary_all, glossary_base, "none", "이 고을")
                else:
                    obj["text"] = fix_particles(replace_raw_ids(obj["text"], node_names, comp_names))
            for v in obj.values():
                polish_event_block(v, src_key)
        elif isinstance(obj, list):
            for v in obj:
                polish_event_block(v, src_key)

    for e in ev_doc.get("events", []):
        polish_event_block(e, e.get("id", "ev"))
    for m in ev_doc.get("main_scenarios", []):
        polish_event_block(m, m.get("id", "sc"))

    # ------------------------------------------------------------
    # 3. 23_tutorial.json 도움말(help 10편) 최신 사양 반영
    # ------------------------------------------------------------
    tut_doc["help"] = build_updated_help()

    # ------------------------------------------------------------
    # 4. 27_road_events.json 동료 77명 전원 야영/명소 한마디 완비
    # ------------------------------------------------------------
    base_banter = [b for b in rd_doc.get("banter", []) if not re.match(r"^bn_\d{3}_cp_", str(b.get("id", "")))]
    rd_doc["banter"] = build_companion_banters(comp_list, base_banter, node_names, node_regions)

    save("24_story.json", st_doc)
    save("20_events.json", ev_doc)
    save("23_tutorial.json", tut_doc)
    save("27_road_events.json", rd_doc)
    print(
        f"[phase_u_polish] 대사 {lines_polished}줄 정제 · hero_variants {hv_added}줄 · "
        f"도움말 {len(tut_doc['help'])}편 최신화 · 동료 한마디 {len(rd_doc['banter'])}건(77명 커버)"
    )


if __name__ == "__main__":
    main()
