#!/usr/bin/env python3
"""Synthesize the chat sound track (no music, no samples) from the cue list.

Usage: python3 sounds.py cues.json out.wav
"""
import json
import sys
import wave

import numpy as np

SR = 48000
rng = np.random.default_rng(7)


def env(n, attack=0.004, decay=0.08):
    t = np.arange(n) / SR
    a = np.clip(t / attack, 0, 1)
    return a * np.exp(-t / decay)


def tone(freq, dur, decay, amp=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return amp * np.sin(2 * np.pi * freq * t) * env(n, decay=decay)


def recv():  # soft two-step "pop" for incoming messages
    a = tone(880, 0.12, 0.035, 0.5)
    b = tone(1320, 0.18, 0.05, 0.45)
    out = np.zeros(int(0.25 * SR))
    out[: len(a)] += a
    o = int(0.055 * SR)
    out[o:o + len(b)] += b
    return out * 0.55


def send():  # rising "swoosh" for own messages
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    f = 500 + 1300 * (t / t[-1]) ** 1.5
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) * np.sin(np.pi * t / t[-1]) ** 2
    noise = np.convolve(rng.standard_normal(n), np.ones(12) / 12, mode="same") * np.sin(np.pi * t / t[-1])
    return (0.35 * s + 0.12 * noise) * 0.8


def key():  # tiny keyboard tick
    n = int(0.018 * SR)
    x = rng.standard_normal(n)
    x = np.diff(np.concatenate([[0], x]))  # high-pass
    return x * env(n, attack=0.0005, decay=0.004) * rng.uniform(0.05, 0.08)


def system():  # gentle chime for system notices
    out = np.zeros(int(0.7 * SR))
    for i, f in enumerate((660, 990)):
        s = tone(f, 0.6, 0.18, 0.28)
        o = int(i * 0.09 * SR)
        out[o:o + len(s)] += s
    return out


def photo():  # pop plus a soft shutter click
    p = recv()
    n = int(0.05 * SR)
    c = rng.standard_normal(n) * env(n, attack=0.0005, decay=0.008) * 0.25
    out = np.zeros(len(p) + n)
    out[:n] += c
    out[int(0.04 * SR):int(0.04 * SR) + len(p)] += p
    return out


def chord(freqs, dur=1.6):
    out = np.zeros(int(dur * SR))
    for i, f in enumerate(freqs):
        s = tone(f, dur - i * 0.08, 0.45, 0.2)
        o = int(i * 0.08 * SR)
        out[o:o + len(s)] += s
    return out


def join():  # bright rising arpeggio when a new person joins the chat
    out = np.zeros(int(0.75 * SR))
    for i, f in enumerate((783.99, 987.77, 1318.51)):
        s = tone(f, 0.5, 0.12, 0.42) + tone(f * 2, 0.5, 0.05, 0.08)
        o = int(i * 0.075 * SR)
        out[o:o + len(s)] += s
    return out * 0.8


SOUNDS = {
    "join": join,
    "recv": recv, "send": send, "key": key, "system": system, "photo": photo,
    "intro": lambda: chord((523.25, 659.25, 783.99)),
    "outro": lambda: chord((587.33, 739.99, 880.0, 1174.66), 2.0),
}


def main():
    data = json.load(open(sys.argv[1]))
    n = int((data["duration"] + 1) * SR)
    mix = np.zeros(n)
    for c in data["cues"]:
        s = SOUNDS[c["type"]]()
        o = int(c["t"] * SR)
        mix[o:o + len(s)] += s[: max(0, n - o)]
    mix = mix[: int(data["duration"] * SR)]
    peak = np.max(np.abs(mix))
    mix = mix / peak * 0.7  # leave headroom; loudness normalized later by ffmpeg
    pcm = (np.stack([mix, mix], axis=1) * 32767).astype(np.int16)
    with wave.open(sys.argv[2], "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"wrote {sys.argv[2]} ({len(mix) / SR:.2f}s)")


if __name__ == "__main__":
    main()
