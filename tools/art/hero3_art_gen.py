#!/usr/bin/env python3
"""주인공 3인 본편용 삽화 8장 + 신규 적 3종 시안을 Codex(ChatGPT 이미지)로 한 장씩 만든다.
결과는 assets/_drafts/hero3_chatgpt/ 에만 저장(게임 폴더는 건드리지 않음). 사용자가 고른 뒤 설치.
  python tools/art/hero3_art_gen.py            없는 것 전부(순서대로)
  python tools/art/hero3_art_gen.py ill_xxx    고른 것만(있어도 다시)
연속 2회 실패하면 사용량 소진으로 보고 멈춘다.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import event_illust_gen as g  # noqa: E402

OUT = g.ROOT / "assets" / "_drafts" / "hero3_chatgpt"

COMMON = ("High-quality mobile game story event illustration, clean line art and vivid cel shading, bright saturated palette, "
          "cinematic wide 16:9 composition, set in pre-modern Joseon Korea. Authentic Joseon hanbok only (women: short jeogori with goreum "
          "ribbon and high-waisted chima; men: jeogori, baji, durumagi, gat or manggeon, sangtu topknot; officials: dallyeong robe and samo hat). "
          "Only the people described, no extra modern-looking bystanders. No modern buildings, glass windows, electric poles, kimono, hanfu, "
          "Japanese-style architecture (except where a Japanese yokai or ghost is explicitly described). "
          "No text, no letters, no Chinese characters on signs, no frame, no UI. Full-bleed 16:9 landscape, no border.")

ENEMY = ("Game enemy character portrait in the same style as a Korean folk-fantasy RPG: bold black outlines, vivid cel shading, "
         "one single full-body creature or figure, centered, crouching threateningly, on a plain pure white background, no shadow, "
         "no text, no frame. Square 1:1. ")

ILLUST = [
    ("ill_hero3_eosa_hwaseong_ledger", "Park Munsu (young Joseon secret royal inspector, eosa, wearing a plain dark scholar's robe and gat) checks "
     "a construction ledger in front of the Hwaseong Haenggung gate of Suwon Fortress while a nervous clerk wipes sweat; stacks of rice sacks and cut stones; morning light."),
    ("ill_hero3_eosa_jeju_gaekju", "Park Munsu in plain traveler's scholar robe stands before an old abandoned merchant inn (gaekju) site outside the west gate of Jeju, "
     "black basalt stone walls, wind, a weathered signboard post without any writing, an old ledger in his hand; Hallasan mountain in the distance."),
    ("ill_hero3_eosa_maphae_finale", "Dramatic climax: Park Munsu in an official dallyeong robe and samo hat raises a bronze horse-engraved maepae (eosa's seal disc) high "
     "in front of a Joseon county government office courtyard, corrupt officials kneeling in shock, yamen guards with staffs, golden dawn light."),
    ("ill_hero3_dosa_yanghwa_ghosts", "Jeon Uchi (free-spirited Joseon Taoist wizard in a loose grey-brown robe with a gourd and a talisman) stands at Yanghwa ferry "
     "on the Han river at night; pale blue sorrowful ghost soldiers of the Imjin war in tattered Japanese ashigaru armor drift over the water, "
     "a horned red oni (Japanese ogre) looms behind them; cold moonlight, gentle melancholy rather than horror."),
    ("ill_hero3_dosa_namhansanseong", "Jeon Uchi, a Joseon Taoist wizard with a talisman, stands before the closed stone gate of Namhansanseong fortress in winter snow; "
     "pale faint ghosts of Qing cavalry soldiers with fur hats and braided queues stand silent in the snow, sad and weary, soft moonlight; sorrowful mood, not scary."),
    ("ill_hero3_dosa_mongmyeok_bongsu", "Jeon Uchi in grey-brown Taoist robe lights a beacon fire at the Mokmyeoksan Bongsudae beacon tower above Hanyang at dusk, "
     "writing a glowing talisman in the air, the tiled rooftops of the Joseon capital and fortress walls below, warm fire glow."),
    ("ill_hero3_dosa_halla_seal", "Climactic scene at Baengnokdam crater lake on Hallasan: Jeon Uchi and his young disciple hold up glowing talismans to seal a huge "
     "dark horse-shaped spirit demon (Yeokcheon Jima) rising from the crater lake; swirling mist, blue-white sacred light, volcanic crater rim and sea clouds."),
    ("ill_hero3_mandeok_hwangjini", "Gaeseong merchant quarter at dusk: Kim Mandeok (Joseon woman merchant in a plain bright hanbok with a bundle) meets the "
     "beautiful gisaeng Hwang Jini holding a geomungo zither, both smiling as they decide to travel together; Songsang merchants' lantern-lit shops behind."),
]
ENEMIES = [
    ("en_imjin_waebyeong_ghost_gpt", "Ghost of an Imjin-war Japanese foot soldier (ashigaru) in tattered lacquered armor and a conical jingasa hat, "
     "pale translucent blue-grey skin and glowing hollow eyes, holding a broken spear, faint wisps trailing from the feet."),
    ("en_byeongja_cheonggun_ghost_gpt", "Ghost of a Qing dynasty cavalry soldier from the 1636 invasion, fur-trimmed hat, braided queue, "
     "ragged quilted armor, pale translucent blue-grey, sorrowful hollow eyes, holding a bent curved sabre, frost clinging to the body."),
    ("en_japan_oni_gpt", "Japanese-style oni ogre, muscular, deep red skin, two sharp horns, tiger-skin loincloth, holding a spiked iron kanabo club, "
     "fierce but slightly cartoonish and cute-menacing, in the same style as a Korean dokkaebi enemy."),
]


def jobs():
    for name, scene in ILLUST:
        yield name, g.HEAD + COMMON + "\nScene to paint: " + scene
    for name, subj in ENEMIES:
        yield name, g.HEAD + ENEMY + subj


def main():
    only = set(sys.argv[1:])
    fails = 0
    for name, prompt in jobs():
        out = OUT / f"{name}.png"
        if only:
            if name not in only:
                continue
        elif out.exists():
            continue
        if g.make(prompt, out):
            fails = 0
        else:
            fails += 1
            if fails >= 2:
                print("연속 실패 — 사용량 소진으로 보고 중단", flush=True)
                break


if __name__ == "__main__":
    main()
