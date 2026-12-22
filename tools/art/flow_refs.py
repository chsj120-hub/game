#!/usr/bin/env python3
"""구글 플로우용 기준 그림 2차(진엔딩·에필로그·유물·권역) — ChatGPT(Codex CLI).
결과: assets/concept/flow_m2/<id>.png, 영상 지시문은 <id>.txt. 있는 그림은 다시 그리지 않는다.
"""
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hero_flow_gen as g  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/concept/flow_m2"
STYLE = ROOT / "assets/concept/p1_candidates/p1_ref_intro_baekdu_landscape.png"
M, E, D = (ROOT / f"assets/concept/flow_m1/select_{n}.png" for n in ("merchant", "eosa", "dosa"))
LOOK = ("IMAGE 1 is only the painting style: warm Korean ink-and-watercolor storybook animation, soft natural light. "
        "Draw one 16:9 landscape still frame, Joseon dynasty Korea, historically correct hanbok and architecture, no text, no letters, no watermark, no frame. ")
HERO = "IMAGE 2 is the main character: keep exactly the same face, hair, clothes and colours. "
# id: (인물 참고, 장면, 영상 지시문)
SHOTS = {
    "end_mandeok_a": (M, "Warm golden sunrise over Jeju harbor, wooden grain ships docked at a busy pier, joyful villagers, elders and children waving; the main character stands among them seen from the side.",
                      "Gentle slow pan across the harbor, villagers waving, sea sparkling, flags fluttering. Keep the painting style. No text."),
    "end_mandeok_b": (M, "Medium close-up of the main character on the Jeju pier looking out at the sunlit ocean with a deeply moved warm smile.",
                      "Slow push-in, hair ribbon and skirt moving in the sea breeze, eyes glistening, gentle smile. Keep the face unchanged. No text."),
    "end_eosa_a": (E, "Bright blue sky over a wide Hanyang street before the palace gate, a peaceful envoy procession returning, townspeople greeting them, pink blossom petals; the main character walks at the front.",
                   "Sweeping slow wide shot, the procession walking, petals drifting. Keep the painting style. No text."),
    "end_eosa_b": (E, "Medium close-up of the main character looking up at the clear sky over Hanyang with a serene proud smile, holding a rolled scroll.",
                   "Slow tilt-up, robe ties moving in the breeze, warm sunlight on the face. Keep the face unchanged. No text."),
    "end_dosa_a": (None, "Wide aerial view of the Hallasan crater lake and layered Korean mountain ridges in pure morning light, a soft golden glow settling over green valleys and small villages, no people.",
                   "Slow wide aerial move, clouds parting, golden light spreading over the valleys. No people. No text."),
    "end_dosa_b": (D, "Medium shot of the main character on a breezy mountain ridge, touching the hat brim with a carefree smile and waving toward villages far below.",
                   "Slow crane-up, robe fluttering in the wind, the character waves gently. Keep the face unchanged. No text."),
    "epi_letter": (None, "Close-up of a small folded Korean hanji paper letter with childish brush strokes that are not readable, held down by a smooth sea pebble on wooden steps at dawn, no people.",
                   "Static shot, morning breeze fluttering the paper corner, soft shadows shifting. No people."),
    "epi_seeds": (None, "Close-up of a small woven hemp seed pouch tied with yellow straw string on a sunlit stone wall beside a blooming wildflower, no people.",
                  "Static shot, gentle wind swaying the wildflower, warm golden hour glow. No people."),
    "leg_seokguram": (None, "Interior of the Seokguram stone grotto in Gyeongju at sunrise: the seated stone Buddha on a lotus pedestal inside the domed chamber, a golden sunbeam across it, no people.",
                      "Slow push-in, the morning sunbeam gradually brightening the statue, dust motes floating. The statue does not move. No people."),
    "leg_incense": (None, "Close-up of the Baekje gilt-bronze incense burner (dragon base, lotus bowl, mountain-shaped lid with a phoenix on top) on a dark wooden table in soft lantern light, no people.",
                    "Slow orbit-like push-in, thin white incense smoke rising and curling. The object keeps its shape. No people."),
    "leg_mireuksa": (None, "The ancient stone pagoda of Mireuksa temple site in Iksan, tall against a wide sunset sky with tall grass in front, no people.",
                     "Slow tilt-up, clouds drifting, grass swaying in the evening breeze. The pagoda does not move. No people."),
    "leg_hwaseong": (None, "Hwahongmun water gate and Banghwasuryujeong pavilion of Suwon Hwaseong fortress reflected in a calm pond lined with willows in spring, no people.",
                     "Static shot with gentle water ripples and willow branches swaying. Buildings do not move. No people."),
    "leg_baekdu": (None, "Panoramic view of the Cheonji crater lake of Baekdu mountain with rugged peaks at dawn under golden clouds, no people.",
                   "Slow aerial pan, water rippling softly, clouds moving. No people."),
    "reg_hanyang": (None, "Wide view of palace roofs and a lively Hanyang market street in soft morning sunlight, cloth banners, small townspeople.",
                    "Slow forward move, banners fluttering, people walking. Keep the painting style. No text."),
    "reg_gangwon": (None, "Geumgang mountain waterfall pouring into a clear emerald pool among autumn maples and pines, rising mist, no people.",
                    "Waterfall flowing, mist rising, leaves drifting. Slow push-in. No people."),
    "reg_jeolla": (None, "Golden rice paddies of the Honam plain in autumn wind, a distant wooden pavilion, white herons flying across a warm sky.",
                   "Rice waving like the sea, herons flying across, slow pan. No text."),
    "reg_gyeongsang": (None, "Sunrise over the East Sea, waves around the Daewangam rocky islets near Gyeongju, orange sky reflected on the water, no people.",
                       "Waves rolling gently onto the rocks, sun rising slowly. No people."),
    "reg_jeju": (None, "Jeju island basalt stone walls, yellow canola fields and tangerine orchards under a bright blue sky with Hallasan behind, no people.",
                 "Canola flowers swaying, clouds drifting over Hallasan, slow pan. No people."),
    "sesi_daeboreum": (None, "Luminous full moon rising over a peaceful Korean village hill at night, pine torches glowing warmly along rice paddy ridges, soft moonlight on tiled roofs, no people.",
                       "Static shot, torch flames flickering, moon glow softly pulsing, clouds drifting slowly. No people. No text."),
    "sesi_dano": (None, "An empty wooden swing hanging from a giant lush zelkova tree in a sunlit Korean village meadow in early summer, wildflowers around, no people.",
                  "Static shot, the swing ropes gently swaying in the breeze, leaves rustling, wildflowers moving. No people. No text."),
    "sesi_chuseok": (None, "A traditional Korean wooden veranda at dusk with a bamboo basket of steamed songpyeon rice cakes on pine needles under a bright harvest moon, warm lantern glow, no people.",
                     "Static shot, soft steam rising from the rice cakes, lantern light flickering, moon glowing. No people. No text."),
    "sesi_dongji": (None, "Warm steam rising from an iron cauldron of red bean porridge in a snowy Korean courtyard at twilight, glowing hanji paper doors, no people.",
                    "Static shot, steam rising, snow falling softly, firelight flickering. No people. No text."),
    "camp_night": (None, "A quiet Joseon-era travelers' campsite at night on a grassy hillside: a crackling campfire with an iron pot, a small canvas tent and bedrolls, a bamboo walking staff, a starry sky with a crescent moon, distant mountain silhouettes, no people.",
                   "Static shot, campfire flames flickering, sparks rising, stars twinkling softly, grass swaying slightly. No people. No text."),
}


def shot(sid: str) -> bool:
    hero, scene, motion = SHOTS[sid]
    (OUT / f"{sid}.txt").write_text(motion + "\n", encoding="utf-8")
    refs = [STYLE] + ([hero] if hero else [])
    return g.step(sid, OUT / f"{sid}.png", LOOK + (HERO if hero else "") + scene, refs)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(3) as ex:
        res = list(ex.map(shot, SHOTS))
    print("기준 그림", sum(res), "/", len(res), "실패:", [s for s, r in zip(SHOTS, res) if not r], flush=True)
