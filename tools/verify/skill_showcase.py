"""Capture the live Godot combat effects and master mix in an isolated 720×1280 project.

Run python tools/verify/skill_showcase.py after from an imported local checkout.
The comparison uses evidence/skill_showcase/<tag>/{summary.json,demo.mp4,<id>.png}.
"""
from __future__ import annotations
import argparse
from array import array
import math
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / 'evidence' / 'skill_showcase'
FPS = 30


def render(tag: str, out: Path, engine: str) -> None:
    # Godot Movie Maker reads the editor preview override before processing --resolution.
    # Only the throwaway project gets the full resolution and high JPEG quality.
    with tempfile.TemporaryDirectory(prefix='capture_', dir=OUTPUT) as tmp:
        work = Path(tmp)
        project = (ROOT / 'project.godot').read_text(encoding='utf-8-sig')
        project = re.sub(r'(?m)^window/size/window_(width|height)_override=.*\n', '', project)
        project += '\n[editor]\nmovie_writer/mjpeg_quality=0.98\n'
        (work / 'project.godot').write_text(project, encoding='utf-8')
        for folder in ['game', 'core', 'data', 'scenes']:
            shutil.copytree(ROOT / folder, work / folder)
        # These immutable assets are read by the game, never imported or edited here.
        for folder in ['art', '.godot/imported']:
            shutil.copytree(ROOT / folder, work / folder, copy_function=os.link)
        for filename in ['global_script_class_cache.cfg', 'uid_cache.bin']:
            shutil.copy2(ROOT / '.godot' / filename, work / '.godot' / filename)
        scripts = work / 'tools' / 'verify'
        scripts.mkdir(parents=True)
        for filename in ['shot_audio.gd', 'skill_showcase.gd', 'skill_showcase.tscn']:
            shutil.copy2(ROOT / 'tools' / 'verify' / filename, scripts / filename)
        profile = work / 'profile'
        profile.mkdir()
        env = dict(os.environ, APPDATA=str(profile), LOCALAPPDATA=str(profile),
                   XDG_DATA_HOME=str(profile), SKILL_SHOWCASE=tag)
        cmd = [engine, '--path', str(work), '--resolution', '720x1280', '--position', '18,18',
               '--fixed-fps', str(FPS), '--disable-vsync', '--write-movie', str(work / 'raw.avi'),
               '--quit-after', '1560', 'res://tools/verify/skill_showcase.tscn']
        with (out / 'run.log').open('wb') as log:
            result = subprocess.run(cmd, cwd=work, env=env, timeout=180, stdout=log, stderr=subprocess.STDOUT)
        log = (out / 'run.log').read_text(encoding='utf8', errors='replace')
        if result.returncode or 'ERROR:' in log or 'SHOWCASE' not in log:
            raise RuntimeError(log[:2500])
        summary = json.loads((work / 'evidence' / 'skill_showcase' / tag / 'summary.json').read_text(encoding='utf8'))
        shots = summary['timeline']
        events = summary['events']
        assert summary['errors_logged'] == 0 and summary['count'] == 17
        assert all(summary['played'].get(e['id'], 0) for e in events)
        assert len({e['id'] for e in events if e['id'].startswith('atk_')}) == 7
        assert len({e['id'] for e in events if e['id'].startswith('skill_')}) == 17
        start = shots[0]['start'] + 1
        for shot in shots:
            frames = [e['frame'] for e in events if shot['start'] <= e['frame'] < shot['start'] + summary['frames']]
            shot['start'] += 1 - start
            shot['event'] = frames[0] + 1 - start
            shot['seconds'] = shot['start'] / FPS
            shot['poster'] = shot['event'] + (1 if shot['kind'] == 'attack' else 6)
        for e in events:
            e['frame'] += 1 - start
        duration = summary['frames'] * len(shots) / FPS
        summary['seconds'] = duration
        run = ['ffmpeg', '-nostdin', '-v', 'error', '-y']
        subprocess.run(run + ['-i', str(work / 'raw.avi'), '-ss', str(start/FPS), '-t', str(duration),
                              '-c:v', 'libx264', '-threads', '5', '-preset', 'fast', '-crf', '15',
                              '-g', str(summary['frames']), '-sc_threshold', '0', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '224k', '-movflags', '+faststart',
                              str(out / 'demo.mp4')], check=True)
        metadata = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-show_streams',
                              '-print_format', 'json', str(out / 'demo.mp4')]))
        video, audio = metadata['streams']
        assert (video['width'],video['height']) == (720,1280) and audio['codec_name']=='aac'
        assert abs(float(video['duration']) - duration) < 0.04 and abs(float(audio['duration']) - duration) < 0.05
        pcm = array('h', subprocess.check_output(run + ['-i',str(out / 'demo.mp4'),'-vn',
                                                       '-ac','2','-ar','48000','-f','s16le','-']))
        frame_samples = 48000 * 2 // FPS
        for shot in shots:
            a = shot['start'] * frame_samples
            audio_slice = pcm[a:a + summary['frames'] * frame_samples]
            peak = max(abs(x) for x in audio_slice)
            if not peak:
                raise RuntimeError('Silent audio in ' + shot['id'])
            shot['peak_dbfs'] = round(20 * math.log10(peak / 32768), 2)
        frames_filter = '+'.join(f"eq(n\\,{s['poster']})" for s in shots)
        subprocess.run(run + ['-i', str(out / 'demo.mp4'), '-vf', 'select='+frames_filter,
                              '-fps_mode', 'passthrough', str(work / '%03d.png')], check=True)
        for i, shot in enumerate(shots, start=1):
            shutil.copy2(work / f'{i:03d}.png', out / (shot['id'] + '.png'))
        (out / 'summary.json').write_text(json.dumps(summary, indent=2, ensure_ascii=False),encoding='utf8')
        print('Verified', out / 'demo.mp4', duration, 'sec', len(shots), 'scenes', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('tag')
    parser.add_argument('--godot', default=shutil.which('Godot_v4.7.2-stable_win64_console.exe') or shutil.which('godot'))
    args = parser.parse_args()
    if not args.tag.isidentifier() or not args.godot:
        parser.error('Use a simple output name and supply --godot if missing from PATH.')
    if json.loads((ROOT/'data/config/balance.json').read_text(encoding='utf-8-sig'))['backend']['mode'] != 'local':
        parser.error('This verifier needs a local checkout.')
    dest = OUTPUT / args.tag
    dest.mkdir(exist_ok=True, parents=True)
    render(args.tag, dest, args.godot)
