#!/usr/bin/env python3
"""Generate Overgrown's cozy adaptive music tracks (and optional hero SFX).

Supports ElevenLabs Music API (POST /v1/music) and Sound Generation API
(POST /v1/sound-generation), converting outputs to seamless loopable Ogg Vorbis
files via ffmpeg. Also includes a deterministic cozy synthesizer fallback
(--fallback) so tracks can be generated offline or without an API key.

Security: never prints, logs, or commits any API key.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import random
import struct
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MUSIC_DIR = ROOT / "assets" / "audio" / "music"
SFX_DIR = ROOT / "assets" / "audio"
SAMPLE_RATE = 44100

TRACK_SPECS = [
    {
        "id": "front_lawn",
        "filename": "front_lawn.ogg",
        "duration_ms": 32000,
        "sound_gen_seconds": 9.5,
        "prompt": (
            "Cozy sunlit garden game background music loop, gentle fingerpicked "
            "acoustic guitar chords with soft wooden marimba and warm kalimba "
            "melody, peaceful afternoon breeze vibe, 96 BPM, C major, clean warm "
            "acoustic mix, seamless loopable instrumental, no vocals, no drums"
        ),
    },
    {
        "id": "orchard",
        "filename": "orchard.ogg",
        "duration_ms": 32000,
        "sound_gen_seconds": 8.5,
        "prompt": (
            "Cozy subtle autumn orchard game background music loop, slow gentle "
            "nylon acoustic guitar fingerpicking with warm soft cello pad and "
            "mellow plucked chords, relaxed unhurried golden afternoon mood, "
            "very soft understated mix that stays in the background, 78 BPM, "
            "G major, seamless loopable instrumental, no flute, no wind instruments, "
            "no vocals, no percussion"
        ),
    },
    {
        "id": "pond",
        "filename": "pond.ogg",
        "duration_ms": 32000,
        "sound_gen_seconds": 9.5,
        "prompt": (
            "Serene cozy wetland pond game background music loop, delicate harp "
            "arpeggios and soft kalimba ripples with airy warm ambient pad, "
            "peaceful lily pad water reflection mood, 84 BPM, F lydian, gentle "
            "spacious mix, seamless loopable instrumental, no vocals"
        ),
    },
]

SFX_SPECS = [
    {
        "id": "upgrade_chime",
        "filename": "upgrade_chime.ogg",
        "duration_seconds": 1.2,
        "loop": False,
        "prompt": (
            "Cozy video game upgrade chime, bright warm wooden marimba and soft "
            "bell arpeggio ascending major chord, clean crisp short jingle"
        ),
    },
    {
        "id": "treasure_jingle",
        "filename": "treasure_jingle.ogg",
        "duration_seconds": 1.6,
        "loop": False,
        "prompt": (
            "Cozy garden game treasure discovery jingle, sparkling harp glissando "
            "and warm kalimba chord, cheerful gentle reward chime"
        ),
    },
]

ALL_SFX_SPECS = [
    {
        "id": "click",
        "filename": "click.ogg",
        "duration_seconds": 0.5,
        "loop": False,
        "prompt": "Cozy game UI soft wooden button click, gentle warm tactile tap, short clean sound effect",
    },
    {
        "id": "coin",
        "filename": "coin.ogg",
        "duration_seconds": 0.5,
        "loop": False,
        "prompt": "Soft gentle cozy game coin pickup clink, light warm bell tick, subtle short sound effect",
    },
    {
        "id": "cut_1",
        "filename": "cut_1.ogg",
        "duration_seconds": 0.5,
        "loop": False,
        "prompt": "Crisp fresh grass blades being snipped by a small electric lawnmower, short clean gardening swish",
    },
    {
        "id": "cut_2",
        "filename": "cut_2.ogg",
        "duration_seconds": 0.5,
        "loop": False,
        "prompt": "Short crisp lawn grass trim snip sound, soft garden shears slicing fresh green grass",
    },
    {
        "id": "cut_3",
        "filename": "cut_3.ogg",
        "duration_seconds": 0.5,
        "loop": False,
        "prompt": "Light airy grass cutting swish, small mower blade trimming soft garden grass, short clean clip",
    },
    {
        "id": "cut_4",
        "filename": "cut_4.ogg",
        "duration_seconds": 0.5,
        "loop": False,
        "prompt": "Delicate wildflower snip with a tiny bright sparkle chime, cozy gardening short sound effect",
    },
    {
        "id": "find",
        "filename": "find.ogg",
        "duration_seconds": 1.2,
        "loop": False,
        "prompt": "Warm cozy video game milestone chime, soft wooden marimba and gentle bell chord, pleasant reward sound",
    },
    {
        "id": "upgrade",
        "filename": "upgrade.ogg",
        "duration_seconds": 1.0,
        "loop": False,
        "prompt": "Satisfying cozy mechanical snap followed by a bright warm wooden chime, robot mower upgrade sound",
    },
    {
        "id": "power_up",
        "filename": "power_up.ogg",
        "duration_seconds": 1.2,
        "loop": False,
        "prompt": "Cute small electric robot lawnmower powering up, gentle smooth rising electric motor whirr and friendly beep",
    },
    {
        "id": "power_down",
        "filename": "power_down.ogg",
        "duration_seconds": 1.4,
        "loop": False,
        "prompt": "Cute small electric robot lawnmower powering down, gentle descending electric whirr into soft sleep tone",
    },
    {
        "id": "motor_loop",
        "filename": "motor_loop.ogg",
        "duration_seconds": 4.5,
        "loop": True,
        "crossfade_sec": 0.6,
        "prompt": "Steady quiet small electric robot lawnmower motor hum and soft spinning blades purr, smooth seamless loop",
    },
    {
        "id": "ambience",
        "filename": "ambience.ogg",
        "duration_seconds": 10.0,
        "loop": True,
        "crossfade_sec": 1.2,
        "prompt": "Peaceful sunlit backyard garden ambience, gentle warm breeze rustling leaves and soft distant songbirds, seamless loop",
    },
    {
        "id": "bramble_crunch",
        "filename": "bramble_crunch.ogg",
        "duration_seconds": 0.6,
        "loop": False,
        "prompt": "Crisp dry woody twigs and thorny bramble bush crunching under mower blades, short tactile garden sound",
    },
    {
        "id": "reed_slice",
        "filename": "reed_slice.ogg",
        "duration_seconds": 0.6,
        "loop": False,
        "prompt": "Clean wet marsh reeds being sliced cleanly, crisp fibrous swish and hollow snap, short sound effect",
    },
    {
        "id": "water_splash",
        "filename": "water_splash.ogg",
        "duration_seconds": 0.6,
        "loop": False,
        "prompt": "Gentle shallow pond water splash and soft droplets from small wheels rolling through puddles, cozy sound",
    },
    {
        "id": "apple_squish",
        "filename": "apple_squish.ogg",
        "duration_seconds": 0.6,
        "loop": False,
        "prompt": "Juicy ripe orchard apple crisp crunch and playful pop, short cozy game harvest sound effect",
    },
]


def load_api_key(key_file: str | None) -> str | None:
    if key_file:
        p = Path(key_file)
        if p.is_file():
            key = p.read_text(encoding="utf-8").strip()
            if key:
                return key
    env_key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    return env_key or None


def call_elevenlabs(url: str, api_key: str, payload: dict) -> bytes:
    req = urllib.request.Request(url, method="POST")
    req.add_header("xi-api-key", api_key)
    req.add_header("Content-Type", "application/json")
    req.add_header("Accept", "audio/mpeg")
    data = json.dumps(payload).encode("utf-8")
    try:
        with urllib.request.urlopen(req, data=data, timeout=180) as resp:
            return resp.read()
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", "replace")[:400]
        raise RuntimeError(f"HTTP {exc.code} from {url}: {body}") from exc


def convert_to_loopable_ogg(src_path: Path, dst_path: Path, crossfade_sec: float = 1.6) -> None:
    """Decode audio, apply a seamless tail-to-head crossfade, and encode Ogg Vorbis."""
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        raw_wav = Path(tmp) / "raw.wav"
        loop_wav = Path(tmp) / "loop.wav"
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-i", str(src_path),
                "-ar", str(SAMPLE_RATE),
                "-ac", "2",
                "-c:a", "pcm_s16le",
                str(raw_wav),
            ],
            check=True,
        )
        if crossfade_sec > 0.0:
            _apply_wav_loop_crossfade(raw_wav, loop_wav, crossfade_sec)
            encode_src = loop_wav
        else:
            encode_src = raw_wav

        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-i", str(encode_src),
                "-c:a", "libvorbis",
                "-q:a", "4",
                str(dst_path),
            ],
            check=True,
        )


def _apply_wav_loop_crossfade(in_wav: Path, out_wav: Path, fade_sec: float) -> None:
    """Fold the final fade_sec of a stereo 16-bit WAV into the start for seamless looping."""
    with wave.open(str(in_wav), "rb") as wf:
        nch = wf.getnchannels()
        sr = wf.getframerate()
        nframes = wf.getnframes()
        raw = wf.readframes(nframes)

    samples = list(struct.unpack(f"<{nframes * nch}h", raw))
    fade_frames = min(int(fade_sec * sr), nframes // 4)
    if fade_frames < 64:
        out_wav.write_bytes(in_wav.read_bytes())
        return

    body_frames = nframes - fade_frames
    out = samples[: body_frames * nch]
    for i in range(fade_frames):
        t = i / fade_frames
        # Equal-power crossfade between tail (fading out) and head (fading in)
        w_in = math.sin(t * math.pi * 0.5)
        w_out = math.cos(t * math.pi * 0.5)
        head_base = i * nch
        tail_base = (body_frames + i) * nch
        for c in range(nch):
            v = out[head_base + c] * w_in + samples[tail_base + c] * w_out
            out[head_base + c] = max(-32768, min(32767, int(round(v))))

    with wave.open(str(out_wav), "wb") as wf:
        wf.setnchannels(nch)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(struct.pack(f"<{len(out)}h", *out))


# ---------------------------------------------------------------------------
# Offline cozy procedural music fallback (polyphonic stereo synthesis)
# ---------------------------------------------------------------------------

def _midi_to_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def _add_voice(
    left: list[float],
    right: list[float],
    start_sec: float,
    dur_sec: float,
    freq: float,
    amp: float,
    pan: float,
    kind: str,
    total_frames: int,
) -> None:
    """Render one acoustic-like note into stereo buffers with wrap-around for seamless loops."""
    n = int(dur_sec * SAMPLE_RATE)
    start_i = int(start_sec * SAMPLE_RATE)
    gain_l = amp * math.cos((pan + 1.0) * math.pi * 0.25)
    gain_r = amp * math.sin((pan + 1.0) * math.pi * 0.25)
    two_pi_f = 2.0 * math.pi * freq / SAMPLE_RATE

    for k in range(n):
        t = k / SAMPLE_RATE
        idx = (start_i + k) % total_frames
        if kind == "guitar":
            attack = min(t / 0.008, 1.0)
            decay = math.exp(-t * 2.8)
            env = attack * decay
            p = two_pi_f * k
            s = (
                math.sin(p)
                + 0.42 * math.sin(2.0 * p) * math.exp(-t * 1.4)
                + 0.20 * math.sin(3.0 * p) * math.exp(-t * 2.6)
                + 0.08 * math.sin(4.0 * p) * math.exp(-t * 4.0)
            )
        elif kind == "kalimba":
            attack = min(t / 0.004, 1.0)
            decay = math.exp(-t * 4.2)
            env = attack * decay
            p = two_pi_f * k
            s = math.sin(p) + 0.16 * math.sin(2.76 * p) * math.exp(-t * 9.0) + 0.08 * math.sin(2.0 * p)
        elif kind == "flute":
            attack = min(t / 0.09, 1.0)
            rel = min(max((dur_sec - t) / 0.14, 0.0), 1.0)
            env = attack * rel * (0.88 + 0.12 * math.sin(2.0 * math.pi * 4.8 * t))
            vib = 1.0 + 0.0045 * math.sin(2.0 * math.pi * 5.0 * t)
            p = two_pi_f * k * vib
            s = math.sin(p) + 0.18 * math.sin(2.0 * p) + 0.04 * math.sin(3.0 * p)
        elif kind == "harp":
            attack = min(t / 0.006, 1.0)
            decay = math.exp(-t * 2.0)
            env = attack * decay
            p = two_pi_f * k
            s = (
                math.sin(p)
                + 0.30 * math.sin(2.0 * p) * math.exp(-t * 1.8)
                + 0.11 * math.sin(3.0 * p) * math.exp(-t * 3.5)
            )
        else:  # soft warm pad
            attack = min(t / 0.65, 1.0)
            rel = min(max((dur_sec - t) / 0.85, 0.0), 1.0)
            env = attack * rel
            p = two_pi_f * k
            s = 0.72 * math.sin(p) + 0.22 * math.sin(2.0 * p) + 0.08 * math.sin(0.5 * p)

        v = s * env
        left[idx] += v * gain_l
        right[idx] += v * gain_r


def _write_stereo_ogg(left: list[float], right: list[float], dst_path: Path) -> None:
    peak = max(max(abs(x) for x in left), max(abs(x) for x in right), 1e-6)
    scale = 0.82 / peak
    n = len(left)
    pcm = bytearray(n * 4)
    for i in range(n):
        lv = max(-32768, min(32767, int(left[i] * scale * 32767.0)))
        rv = max(-32768, min(32767, int(right[i] * scale * 32767.0)))
        struct.pack_into("<hh", pcm, i * 4, lv, rv)

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "synth.wav"
        with wave.open(str(wav_path), "wb") as wf:
            wf.setnchannels(2)
            wf.setsampwidth(2)
            wf.setframerate(SAMPLE_RATE)
            wf.writeframes(pcm)
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-i", str(wav_path),
                "-c:a", "libvorbis",
                "-q:a", "4",
                str(dst_path),
            ],
            check=True,
        )


def synth_fallback_track(track_id: str, dst_path: Path) -> None:
    """Synthesize a warm, musical, seamless-looping cozy acoustic track."""
    if track_id == "front_lawn":
        bpm = 96.0
        bars = 12
        beat = 60.0 / bpm
        total_sec = bars * 4.0 * beat  # 30.0 s exact loop
        nframes = int(round(total_sec * SAMPLE_RATE))
        left = [0.0] * nframes
        right = [0.0] * nframes
        # Cmaj7 - Am7 - Fmaj7 - G6 (warm sunlit progression, 3 cycles = 12 bars)
        chords = [
            [48, 55, 60, 64, 67],
            [45, 52, 57, 60, 64],
            [41, 48, 53, 57, 60],
            [43, 50, 55, 59, 64],
        ]
        melody = [
            (0.0, 76), (1.5, 79), (2.5, 76), (3.5, 72),
            (4.0, 74), (5.5, 72), (6.5, 69), (7.5, 72),
            (8.0, 76), (9.0, 77), (10.0, 76), (11.5, 72),
            (12.0, 74), (13.5, 79), (14.5, 76), (15.5, 74),
        ]
        for bar in range(bars):
            ch = chords[bar % len(chords)]
            t0 = bar * 4.0 * beat
            # Warm fingerpicked acoustic guitar pattern
            pattern = [0, 2, 3, 1, 4, 2, 3, 2]
            for step, ci in enumerate(pattern):
                t = t0 + step * 0.5 * beat
                midi = ch[ci]
                _add_voice(left, right, t, 1.35 * beat, _midi_to_hz(midi), 0.24 if step == 0 else 0.16, -0.25 + 0.08 * ci, "guitar", nframes)
            # Soft warm pad root
            _add_voice(left, right, t0, 4.0 * beat, _midi_to_hz(ch[0]), 0.07, 0.0, "pad", nframes)
        # Gentle kalimba / marimba sunlit melody
        for cycle in range(3):
            base_b = cycle * 16.0
            for b_off, midi in melody:
                if base_b + b_off >= bars * 4.0:
                    continue
                shift = 0 if cycle != 1 else (2 if midi in (76, 79) else 0)
                t = (base_b + b_off) * beat
                _add_voice(left, right, t, 1.1 * beat, _midi_to_hz(midi + shift), 0.17, 0.28, "kalimba", nframes)

    elif track_id == "orchard":
        bpm = 90.0
        bars = 12
        beat = 60.0 / bpm
        total_sec = bars * 4.0 * beat  # 32.0 s exact loop
        nframes = int(round(total_sec * SAMPLE_RATE))
        left = [0.0] * nframes
        right = [0.0] * nframes
        # Gmaj - Em7 - Cadd9 - Dsus4 (warm pastoral folk)
        chords = [
            [43, 50, 55, 59, 62],
            [40, 47, 52, 55, 59],
            [48, 55, 60, 62, 64],
            [50, 57, 62, 66, 69],
        ]
        flute_phrase = [
            (0.0, 1.5, 74), (1.5, 1.0, 76), (2.5, 1.5, 79),
            (4.0, 1.5, 76), (5.5, 1.0, 74), (6.5, 1.5, 71),
            (8.0, 2.0, 72), (10.0, 1.0, 74), (11.0, 1.0, 76),
            (12.0, 2.5, 74), (14.5, 1.5, 71),
        ]
        for bar in range(bars):
            ch = chords[bar % len(chords)]
            t0 = bar * 4.0 * beat
            # Rolling folk guitar waltz-like arpeggio
            for step in range(8):
                ci = [0, 1, 2, 4, 3, 2, 1, 3][step]
                t = t0 + step * 0.5 * beat
                _add_voice(left, right, t, 1.5 * beat, _midi_to_hz(ch[ci]), 0.22 if step % 4 == 0 else 0.14, -0.32 + 0.1 * ci, "guitar", nframes)
            _add_voice(left, right, t0, 4.0 * beat, _midi_to_hz(ch[0]), 0.08, -0.1, "pad", nframes)
        # Pastoral wooden flute lead
        for cycle in range(3):
            base_b = cycle * 16.0
            for b_off, b_dur, midi in flute_phrase:
                if base_b + b_off >= bars * 4.0:
                    continue
                t = (base_b + b_off) * beat
                _add_voice(left, right, t, b_dur * beat, _midi_to_hz(midi), 0.14, 0.22, "flute", nframes)

    else:  # pond
        bpm = 80.0
        bars = 10
        beat = 60.0 / bpm
        total_sec = bars * 4.0 * beat  # 30.0 s exact loop
        nframes = int(round(total_sec * SAMPLE_RATE))
        left = [0.0] * nframes
        right = [0.0] * nframes
        # Fmaj7#11 - Dm9 - Cmaj7 - G6 (serene watery lydian)
        chords = [
            [41, 48, 53, 57, 60, 64],
            [38, 45, 50, 53, 57, 60],
            [48, 55, 60, 64, 67, 71],
            [43, 50, 55, 59, 64, 67],
            [41, 48, 53, 57, 64, 69],
        ]
        rng = random.Random(2026)
        for bar in range(bars):
            ch = chords[bar % len(chords)]
            t0 = bar * 4.0 * beat
            # Lush ambient water pad
            _add_voice(left, right, t0, 4.2 * beat, _midi_to_hz(ch[0]), 0.09, -0.15, "pad", nframes)
            _add_voice(left, right, t0, 4.2 * beat, _midi_to_hz(ch[2]), 0.07, 0.15, "pad", nframes)
            # Flowing harp arpeggios
            for step in range(8):
                ci = [0, 1, 2, 3, 4, 5, 4, 2][step]
                t = t0 + step * 0.5 * beat
                pan = -0.45 + 0.18 * ci
                _add_voice(left, right, t, 2.2 * beat, _midi_to_hz(ch[ci] + 12), 0.14, pan, "harp", nframes)
            # Delicate kalimba water droplets
            for drop in (1.0, 2.5, 3.5):
                midi = rng.choice([ch[3], ch[4], ch[5]]) + 12
                _add_voice(left, right, t0 + drop * beat, 1.4 * beat, _midi_to_hz(midi), 0.11, rng.uniform(-0.35, 0.35), "kalimba", nframes)

    _write_stereo_ogg(left, right, dst_path)


def generate_sfx_list(api_key: str, specs: list[dict]) -> int:
    count = 0
    for spec in specs:
        dst = SFX_DIR / spec["filename"]
        print(f"[elevenlabs/sound-generation] Generating SFX {spec['id']} ({spec['duration_seconds']}s)...")
        payload = {
            "text": spec["prompt"],
            "duration_seconds": spec["duration_seconds"],
            "prompt_influence": 0.45,
        }
        if spec.get("loop"):
            payload["loop"] = True
        try:
            audio_bytes = call_elevenlabs(
                "https://api.elevenlabs.io/v1/sound-generation",
                api_key,
                payload,
            )
        except RuntimeError as exc:
            if "HTTP 422" in str(exc) and "loop" in payload:
                payload.pop("loop", None)
                audio_bytes = call_elevenlabs(
                    "https://api.elevenlabs.io/v1/sound-generation",
                    api_key,
                    payload,
                )
            else:
                print(f"[elevenlabs] Failed SFX {spec['id']}: {exc}", file=sys.stderr)
                continue
        with tempfile.TemporaryDirectory() as tmp:
            raw_mp3 = Path(tmp) / f"{spec['id']}.mp3"
            raw_mp3.write_bytes(audio_bytes)
            fade = float(spec.get("crossfade_sec", 0.0)) if spec.get("loop") else 0.0
            convert_to_loopable_ogg(raw_mp3, dst, crossfade_sec=fade)
        print(f"[elevenlabs] Saved SFX -> {dst} ({dst.stat().st_size} bytes)")
        count += 1
    return count


def generate_tracks(
    api_key: str | None,
    fallback: bool,
    include_sfx: bool,
    all_sfx_only: bool = False,
    track_filter: str | None = None,
) -> int:
    if all_sfx_only:
        if not api_key:
            print("Error: --all-sfx requires an ElevenLabs API key.", file=sys.stderr)
            return 1
        n = generate_sfx_list(api_key, ALL_SFX_SPECS)
        print(f"Done. Generated {n}/{len(ALL_SFX_SPECS)} SFX assets.")
        return 0 if n == len(ALL_SFX_SPECS) else 1

    MUSIC_DIR.mkdir(parents=True, exist_ok=True)
    generated = []
    use_sound_gen_for_music = False
    specs = [s for s in TRACK_SPECS if not track_filter or s["id"] == track_filter]
    if track_filter and not specs:
        print(f"Error: unknown track '{track_filter}'.", file=sys.stderr)
        return 1

    for spec in specs:
        dst = MUSIC_DIR / spec["filename"]
        if fallback or not api_key:
            print(f"[fallback] Synthesizing {spec['id']} -> {dst}")
            synth_fallback_track(spec["id"], dst)
            generated.append(dst)
            continue

        audio_bytes = None
        if not use_sound_gen_for_music:
            try:
                print(f"[elevenlabs/music] Generating {spec['id']} ({spec['duration_ms']} ms)...")
                audio_bytes = call_elevenlabs(
                    "https://api.elevenlabs.io/v1/music",
                    api_key,
                    {
                        "prompt": spec["prompt"],
                        "music_length_ms": spec["duration_ms"],
                        "force_instrumental": True,
                    },
                )
            except RuntimeError as exc:
                if "HTTP 402" in str(exc) or "paid_plan_required" in str(exc):
                    print("[elevenlabs] /v1/music requires a paid plan; switching to /v1/sound-generation.")
                    use_sound_gen_for_music = True
                else:
                    raise

        if audio_bytes is None:
            dur = float(spec.get("sound_gen_seconds", 9.5))
            print(f"[elevenlabs/sound-generation] Generating {spec['id']} ({dur}s loop)...")
            payload = {
                "text": spec["prompt"],
                "duration_seconds": dur,
                "prompt_influence": 0.45,
                "loop": True,
            }
            try:
                audio_bytes = call_elevenlabs(
                    "https://api.elevenlabs.io/v1/sound-generation",
                    api_key,
                    payload,
                )
            except RuntimeError as exc:
                if "HTTP 422" in str(exc):
                    payload.pop("loop", None)
                    audio_bytes = call_elevenlabs(
                        "https://api.elevenlabs.io/v1/sound-generation",
                        api_key,
                        payload,
                    )
                else:
                    raise

        with tempfile.TemporaryDirectory() as tmp:
            raw_mp3 = Path(tmp) / f"{spec['id']}.mp3"
            raw_mp3.write_bytes(audio_bytes)
            convert_to_loopable_ogg(raw_mp3, dst, crossfade_sec=1.2)
        print(f"[elevenlabs] Saved loopable Ogg -> {dst} ({dst.stat().st_size} bytes)")
        generated.append(dst)

    if include_sfx and api_key and not fallback:
        generate_sfx_list(api_key, SFX_SPECS)

    print(f"Done. Generated {len(generated)} music tracks.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--key-file", help="Path to file containing ElevenLabs API key (sk_...)")
    parser.add_argument("--fallback", action="store_true", help="Synthesize cozy tracks offline without calling ElevenLabs")
    parser.add_argument("--sfx", action="store_true", help="Also generate hero SFX via ElevenLabs /v1/sound-generation")
    parser.add_argument("--all-sfx", action="store_true", help="Regenerate all game SFX, motor loop, and ambience via ElevenLabs")
    parser.add_argument("--track", help="Generate only one specific track id (front_lawn, orchard, pond)")
    args = parser.parse_args()

    api_key = None if args.fallback else load_api_key(args.key_file)
    if not args.fallback and not api_key:
        print("Error: no ElevenLabs API key found. Pass --key-file, set ELEVENLABS_API_KEY, or use --fallback.", file=sys.stderr)
        return 1

    try:
        return generate_tracks(api_key, args.fallback, args.sfx, args.all_sfx, args.track)
    except Exception as exc:
        print(f"Generation failed: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
