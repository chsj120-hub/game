# 배치 프롬프트 (자동 생성: tools/gen_asset_manifest.py · 문구 사전: tools/prompt_lib.py)

모든 prompt = 본문 + 복식 고증(인물) + 공통 스타일 + 규격 꼬리. negative 열은 생성기의 negative prompt 칸에 넣는다.

화풍(v2, 2026-12-01): 수묵·동양화는 참고만. 종류별 3트랙 — tools/prompt_lib.py style(kind)

- 도트(icon·sprite·marker·battle_bg·parallax): `cute high-resolution pixel art game sprite, crisp clean pixels like an upscaled 64x64 sprite, bold dark outline, bright saturated colors with soft two-step shading, light from the upper left, friendly cozy RPG look, Korean Joseon-era subject drawn accurately`
- 일러스트(portrait·scene·minigame): `high-quality mobile game character illustration, clean line art and vivid cel shading, semi-realistic anime style, bright saturated palette of clear sky blue, fresh green, indigo navy and tangerine orange accents, matches a cute pixel-art game, historically accurate Joseon costume`
- 지도(region_map·overworld): `bright cute game world map, top-down view, soft painted terrain with clear readable shapes, green plains, darker green mountains with simple ridges, blue rivers and sea with a light shoreline band, same palette as a cute pixel-art RPG`

기준 이미지 assets/concept/anchors/ 를 참조 이미지로 함께 넣는다(Gemini → ComfyUI FLUX.2 Klein). 애매한 아이콘은 v2/*.csv 의 tool=gemini.

| 배치 | 건수 |
|---|---|
| battle_bg.csv | 17 |
| icons_accessory.csv | 146 |
| icons_armor.csv | 31 |
| icons_book.csv | 84 |
| icons_capture.csv | 20 |
| icons_food.csv | 78 |
| icons_herb.csv | 52 |
| icons_material.csv | 77 |
| icons_mount.csv | 10 |
| icons_recipe.csv | 52 |
| icons_record.csv | 379 |
| icons_shoes.csv | 22 |
| icons_specialty.csv | 121 |
| icons_weapon.csv | 97 |
| illust.csv | 175 |
| maps.csv | 18 |
| markers.csv | 30 |
| minigames.csv | 24 |
| minigames_heritage.csv | 17 |
| parallax.csv | 51 |
| portraits_companion.csv | 77 |
| portraits_enemy.csv | 47 |
| portraits_hero.csv | 22 |
| portraits_npc.csv | 10 |
| scenes.csv | 15 |
| scenes_landmarks.csv | 45 |
| sprites.csv | 83 |
| sprites_enemy.csv | 47 |
