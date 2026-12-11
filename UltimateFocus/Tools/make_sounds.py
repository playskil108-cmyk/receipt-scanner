#!/usr/bin/env python3
"""얼티밋 포커스용 알림음/배경음을 합성해서 WAV로 저장합니다.
사용법: python3 Tools/make_sounds.py iOS/Resources/Sounds
(모든 소리는 이 스크립트가 수학적으로 만들어 낸 것이라 저작권 걱정이 없습니다.)
"""
import sys, os, wave
import numpy as np

SR = 22050
rng = np.random.default_rng(7)
out = sys.argv[1] if len(sys.argv) > 1 else "."
os.makedirs(out, exist_ok=True)

def save(name, x, peak=0.85):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(out, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)

def t(sec):
    return np.arange(int(SR * sec)) / SR

def partials(f0, ratios, amps, decays, dur, attack=0.004):
    tt = t(dur)
    x = np.zeros_like(tt)
    for r, a, d in zip(ratios, amps, decays):
        x += a * np.sin(2 * np.pi * f0 * r * tt + rng.uniform(0, 6.28)) * np.exp(-tt / d)
    env = np.minimum(1, tt / attack)
    return x * env

def seq(notes, gap, dur, make):
    total = gap * (len(notes) - 1) + dur
    x = np.zeros(int(SR * total))
    for i, f in enumerate(notes):
        s = make(f, dur)
        st = int(SR * gap * i)
        x[st:st + len(s)] += s
    return x

# ---------- 알림음 (약 3~4초) ----------
bell = lambda f, d: partials(f, [0.5, 1, 1.19, 1.56, 2.0, 2.74, 3.76], [0.25, 1, 0.45, 0.3, 0.35, 0.2, 0.1], [2.2, 1.6, 1.0, 0.8, 0.6, 0.4, 0.25], d)
save("alarm_bell_clear.wav", seq([1046.5, 1318.5, 1568.0], 0.42, 2.6, bell))
warm = lambda f, d: partials(f, [0.5, 1, 1.5, 2.0, 2.98], [0.6, 1, 0.25, 0.2, 0.08], [2.6, 1.9, 0.9, 0.7, 0.35], d, attack=0.012)
save("alarm_bell_warm.wav", seq([523.25, 659.25, 783.99], 0.5, 2.8, warm))
crisp = lambda f, d: partials(f, [1, 2.0, 2.76, 4.1, 5.4], [1, 0.5, 0.45, 0.25, 0.2], [0.9, 0.5, 0.35, 0.2, 0.12], d, attack=0.002)
save("alarm_bell_crisp.wav", seq([1567.98, 1567.98, 2093.0], 0.28, 1.8, crisp))
piano = lambda f, d: partials(f, [1, 2, 3, 4, 5, 6], [1, 0.45, 0.25, 0.12, 0.07, 0.04], [1.4, 0.9, 0.6, 0.45, 0.3, 0.2], d, attack=0.006)
save("alarm_piano_soft.wav", seq([523.25, 659.25, 783.99, 1046.5], 0.33, 2.4, piano))
glass = lambda f, d: partials(f, [1, 2.32, 4.25, 6.63], [1, 0.4, 0.2, 0.08], [1.8, 0.8, 0.4, 0.2], d, attack=0.003)
save("alarm_glass_clear.wav", seq([1760, 2217.5, 2637], 0.25, 2.2, glass))
glass_soft = lambda f, d: partials(f, [1, 2.32, 4.25], [1, 0.25, 0.08], [2.4, 1.0, 0.4], d, attack=0.03)
save("alarm_glass_soft.wav", seq([1318.5, 1760], 0.6, 2.8, glass_soft))
sparkle_notes = [2093, 2637, 3136, 2637, 3520, 4186]
save("alarm_glass_sparkle.wav", seq(sparkle_notes, 0.12, 1.6, glass))
marimba = lambda f, d: partials(f, [1, 3.93, 9.2], [1, 0.35, 0.08], [0.55, 0.12, 0.05], d, attack=0.002)
save("alarm_marimba.wav", seq([523.25, 659.25, 783.99, 659.25, 1046.5], 0.16, 1.4, marimba))

# ---------- 배경음 (20초, 이음새 없이 반복) ----------
AMB = 20.0
N = int(SR * AMB)
FADE = int(SR * 1.5)

def loopable(x):
    # 끝 1.5초를 앞쪽에 크로스페이드해서 끊김 없이 반복되게 만듭니다.
    head, tail = x[:FADE], x[-FADE:]
    w = np.linspace(0, 1, FADE)
    y = x[:-FADE].copy()
    y[:FADE] = head * w + tail * (1 - w)
    return y

def onepole(x, a):
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)):
        s += a * (x[i] - s); y[i] = s
    return y

def pink(n):
    w = rng.standard_normal(n)
    f = np.fft.rfft(w); k = np.arange(len(f)); k[0] = 1
    return np.fft.irfft(f / np.sqrt(k), n)

def brown(n):
    b = np.cumsum(rng.standard_normal(n)); b -= onepole(b, 0.0005)
    return b

n = N + FADE
tt = np.arange(n) / SR

# 비오는 날: 핑크노이즈 + 빗방울
rain = pink(n) * 0.6
for _ in range(1400):
    p = rng.integers(0, n - 400); f = rng.uniform(2500, 7000)
    seg = np.arange(300) / SR
    rain[p:p + 300] += rng.uniform(0.05, 0.25) * np.sin(2 * np.pi * f * seg) * np.exp(-seg / 0.004)
save("amb_rain.wav", loopable(rain), 0.6)

# 해안가: 브라운노이즈에 느린 파도 엔벨로프 (주기 = 20초/3 → 반복과 맞물림)
waves = brown(n)
env = 0.35 + 0.65 * (0.5 - 0.5 * np.cos(2 * np.pi * tt * 3 / AMB)) ** 2
save("amb_waves.wav", loopable(waves * env + 0.15 * pink(n) * env), 0.6)

# 작은 개울가: 밝은 노이즈 + 빠른 물결 변조
w = rng.standard_normal(n)
hp = w - onepole(w, 0.2)
mod = 0.6 + 0.4 * np.abs(onepole(rng.standard_normal(n), 0.002)) * 8
stream = onepole(hp, 0.5) * np.clip(mod, 0.2, 1.6)
for _ in range(500):
    p = rng.integers(0, n - 600); f = rng.uniform(600, 1800)
    seg = np.arange(500) / SR
    stream[p:p + 500] += 0.08 * np.sin(2 * np.pi * (f + 3000 * seg) * seg) * np.exp(-seg / 0.01)
save("amb_stream.wav", loopable(stream), 0.55)

# 벽난로: 낮은 웅웅거림 + 탁탁 튀는 소리
fire = brown(n) * 0.7 + 0.2 * onepole(rng.standard_normal(n), 0.05)
for _ in range(900):
    p = rng.integers(0, n - 200); L = rng.integers(20, 160)
    fire[p:p + L] += rng.uniform(0.3, 1.6) * rng.standard_normal(L) * np.exp(-np.arange(L) / (L / 4))
save("amb_fire.wav", loopable(fire), 0.6)

# 밤의 숲: 잔잔한 바람 + 귀뚜라미
forest = 0.5 * onepole(pink(n), 0.08)
for k in range(int(AMB * 1.4)):
    start = k / 1.4 + rng.uniform(0, 0.2)
    f = rng.choice([4300, 4700, 5100])
    for c in range(3):
        st = int(SR * (start + c * 0.07));
        if st + 900 >= n: break
        seg = np.arange(900) / SR
        forest[st:st + 900] += 0.12 * np.sin(2 * np.pi * f * seg) * np.sin(np.pi * seg / seg[-1]) * (0.5 + 0.5 * np.sin(2 * np.pi * 55 * seg))
save("amb_forest.wav", loopable(forest), 0.5)

print("done:", sorted(os.listdir(out)))
