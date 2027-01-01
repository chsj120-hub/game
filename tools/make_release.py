#!/usr/bin/env python
"""배포판 만들기 — 원본 화질판(build/full)과 압축판(build/small).

    python tools/make_release.py            # 두 벌
    python tools/make_release.py small      # 압축판만
    python tools/make_release.py full       # 원본 화질판만

압축판은 프로젝트를 임시 폴더에 복사해 거기서만 그림과 영상을 줄인다. 원본 assets/ 는 바뀌지 않는다.
- 큰 그림(LOSSY_DIRS)은 손실 압축(WebP, 품질 0.9). 도트·아이콘·화면 틀·이펙트는 번지지 않게 그대로 둔다.
- 영상(ogv)은 품질 5로 다시 만든다(ffmpeg 필요, 소리는 그대로).
임시 폴더는 남겨 두므로 다음에는 바뀐 파일만 다시 만든다. Godot 4.7.2 내보내기 템플릿이 설치되어 있어야 한다.
"""
import json, os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = os.path.join(tempfile.gettempdir(), 'koreanmap_small')
GODOT = os.environ.get('GODOT') or os.path.join(
    os.environ['LOCALAPPDATA'], 'Programs', 'Godot', 'Godot_v4.7.2-stable_win64_console.exe')
EXE = 'DaedongAdventure.exe'
LOSSY_DIRS = ('illust', 'scenes', 'portraits', 'maps', 'battle', 'parallax', 'minigames', 'codex', 'camp')
MASKS = 'assets/maps/masks/'
SKIP = {'.git', '.godot', 'build', 'docs', 'data_src', 'tests', 'tools', 'quest'}
SKIP_ASSETS = {'_drafts', '_backup', 'concept', 'prompts'}
QUALITY = '0.9'
VIDEO_Q = '5'


def run_godot(path, *args):
    r = subprocess.run([GODOT, '--headless', '--path', path, *args], capture_output=True, text=True,
                       encoding='utf-8', errors='replace')
    bad = [l for l in (r.stdout + r.stderr).splitlines() if 'SCRIPT ERROR' in l or 'export' in l.lower() and 'ERROR' in l]
    if r.returncode or bad:
        print('\n'.join(bad[:8]) or r.stderr[-1500:])
        sys.exit('Godot 실패 (코드 %d)' % r.returncode)


def is_lossy(rel):
    p = rel.split('/')
    if rel.startswith(MASKS):  # 지형 마스크는 픽셀 색이 곧 데이터라 손실 압축하면 안 된다
        return False
    return len(p) > 2 and p[0] == 'assets' and p[1] in LOSSY_DIRS and rel.endswith('.png.import')


def sync():
    """바뀐 파일만 임시 폴더로 옮긴다. 원본에서 없어진 파일은 임시 폴더에서도 지운다."""
    stamp_file = os.path.join(WORK, '.sync.json')
    old = json.load(open(stamp_file, encoding='utf-8')) if os.path.exists(stamp_file) else {}
    new, videos, copied = {}, [], 0
    for base, dirs, files in os.walk(ROOT):
        rel = os.path.relpath(base, ROOT).replace('\\', '/')
        if rel == '.':
            dirs[:] = [d for d in dirs if d not in SKIP]
        elif rel == 'assets':
            dirs[:] = [d for d in dirs if d not in SKIP_ASSETS]
        for f in files:
            src = os.path.join(base, f)
            r = f if rel == '.' else rel + '/' + f
            st = os.stat(src)
            new[r] = [st.st_size, st.st_mtime_ns]
            if r.startswith(MASKS) and r.endswith('.import'):
                new[r].append('raw')  # 예전에 손실 압축으로 복사해 둔 것을 다시 옮기게 한다
            dst = os.path.join(WORK, r)
            if old.get(r) == new[r] and os.path.exists(dst):
                continue
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            copied += 1
            if r.endswith('.ogv'):
                videos.append((src, dst))
            elif is_lossy(r):
                s = open(src, encoding='utf-8', newline='').read()
                s = s.replace('compress/mode=0', 'compress/mode=1')
                s = re.sub(r'compress/lossy_quality=[\d.]+', 'compress/lossy_quality=' + QUALITY, s)
                open(dst, 'w', encoding='utf-8', newline='').write(s)
            else:
                shutil.copy2(src, dst)
    for r in set(old) - set(new):
        p = os.path.join(WORK, r)
        if os.path.exists(p):
            os.remove(p)

    def encode(job):
        src, dst = job
        tmp = dst + '.tmp.ogv'
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-c:v', 'libtheora', '-q:v', VIDEO_Q, '-c:a', 'copy', tmp], check=True)
        if os.path.getsize(tmp) < os.path.getsize(src):
            os.replace(tmp, dst)
        else:  # 이미 작은 영상은 그대로 쓴다
            os.remove(tmp)
            shutil.copy2(src, dst)
    with ThreadPoolExecutor(max(2, (os.cpu_count() or 4) // 2)) as ex:
        list(ex.map(encode, videos))
    json.dump(new, open(stamp_file, 'w', encoding='utf-8'))
    print('복사 %d개, 영상 %d편' % (copied, len(videos)))


def export(path, kind):
    out = os.path.join(ROOT, 'build', kind)
    os.makedirs(out, exist_ok=True)
    open(os.path.join(ROOT, 'build', '.gdignore'), 'a').close()
    run_godot(path, '--export-release', 'Windows Desktop', os.path.join(out, EXE))
    lic = os.path.join(out, 'licenses')
    os.makedirs(lic, exist_ok=True)
    fonts = os.path.join(ROOT, 'assets', 'fonts')
    for f in os.listdir(fonts):
        if f.startswith('OFL_'):
            shutil.copy2(os.path.join(fonts, f), lic)
    shutil.copy2(os.path.join(ROOT, 'docs', '크레딧_출처.md'), os.path.join(lic, '크레딧_출처.txt'))
    size = sum(os.path.getsize(os.path.join(b, f)) for b, _, fs in os.walk(out) for f in fs)
    print('%s: %s  %.0f MB' % (kind, out, size / 1048576))


def check_free(kind):
    """배포판이 켜져 있으면 Godot 은 새 .pck 를 바꿔 넣지 못하고도 성공이라고 한다. 시작 전에 막는다."""
    pck = os.path.join(ROOT, 'build', kind, EXE.replace('.exe', '.pck'))
    if os.path.exists(pck):
        try:
            os.rename(pck, pck)
        except OSError:
            sys.exit('%s 배포판이 켜져 있습니다. 게임을 끄고 다시 만드세요: %s' % (kind, pck))


def main():
    kinds = sys.argv[1:] or ['full', 'small']
    if set(kinds) - {'full', 'small'}:
        sys.exit(__doc__)
    for k in kinds:
        check_free(k)
    if 'full' in kinds:
        export(ROOT, 'full')
    if 'small' in kinds:
        os.makedirs(WORK, exist_ok=True)
        sync()
        run_godot(WORK, '--import')
        export(WORK, 'small')


if __name__ == '__main__':
    main()
