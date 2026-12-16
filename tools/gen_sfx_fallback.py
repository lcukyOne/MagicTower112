#!/usr/bin/env python3
"""【备用】合成 8-bit 风小音效。

正式用的是 mota-js 的真实音效（素材源/audio/mota-js → Resources/sfx_*.mp3）。
这个脚本只在拿不到外部音源时兜底：跑一次会在 Resources/ 里生成同名 wav，
因为 Sfx 优先找 mp3，生成后不会盖掉现有 mp3，但想彻底回退就删 mp3。

原始说明：生成 8-bit 风的小音效（原版素材包里没有任何音频，只能自己合成）。
输出到 MagicTower112/Resources/*.wav，22050Hz / 单声道 / 16bit。
"""
import math, os, struct, random

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "MagicTower112", "Resources")

def write(name, samples):
    path = os.path.join(OUT, name + ".wav")
    data = b"".join(struct.pack("<h", max(-32767, min(32767, int(s * 32767)))) for s in samples)
    with open(path, "wb") as f:
        f.write(b"RIFF")
        f.write(struct.pack("<I", 36 + len(data)))
        f.write(b"WAVEfmt ")
        f.write(struct.pack("<IHHIIHH", 16, 1, 1, SR, SR * 2, 2, 16))
        f.write(b"data")
        f.write(struct.pack("<I", len(data)))
        f.write(data)
    print("写出", path, len(data), "字节")

def env(i, n, a=0.01, d=0.9):
    """简单的 attack/decay 包络"""
    t = i / n
    if t < a:
        return t / a
    return max(0.0, (1 - (t - a) / (1 - a)) ** (1.0 / max(d, 0.01)))

def tone(n, freq, amp=0.5, shape="sine", decay=1.0):
    out = []
    for i in range(n):
        ph = 2 * math.pi * freq * i / SR
        if shape == "square":
            v = 1.0 if math.sin(ph) >= 0 else -1.0
        elif shape == "saw":
            v = 2 * ((freq * i / SR) % 1.0) - 1
        else:
            v = math.sin(ph)
        out.append(v * amp * env(i, n, 0.02, decay))
    return out

def sweep(n, f0, f1, amp=0.5, shape="square", decay=1.0):
    out, phase = [], 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        phase += 2 * math.pi * f / SR
        v = (1.0 if math.sin(phase) >= 0 else -1.0) if shape == "square" else math.sin(phase)
        out.append(v * amp * env(i, n, 0.01, decay))
    return out

def noise(n, amp=0.35, decay=1.2, lp=0.35):
    out, last = [], 0.0
    for i in range(n):
        last = last * (1 - lp) + random.uniform(-1, 1) * lp
        out.append(last * amp * env(i, n, 0.001, decay))
    return out

def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    return [max(-1.0, min(1.0, v)) for v in out]

def seq(*tracks):
    out = []
    for t in tracks:
        out += t
    return out

ms = lambda d: int(SR * d / 1000)

# 走路：很轻的一下闷响
write("sfx_step", mix(tone(ms(45), 150, 0.28, "sine", 2.2), noise(ms(35), 0.12, 2.5, 0.25)))
# 开门：向下的滑动音 + 木头闷响
write("sfx_door", mix(sweep(ms(160), 320, 110, 0.3, "square", 1.6), noise(ms(120), 0.18, 1.8, 0.2)))
# 拿钥匙：两声清脆铃
write("sfx_key", seq(tone(ms(70), 1180, 0.34, "sine", 1.6), tone(ms(110), 1760, 0.3, "sine", 1.4)))
# 拿道具（药水 / 宝石 / 剑盾）：上行两音
write("sfx_pick", seq(tone(ms(70), 660, 0.3, "sine", 1.4), tone(ms(120), 990, 0.3, "sine", 1.3)))
# 战斗挨打：噪声 + 低频锤
write("sfx_hit", mix(noise(ms(110), 0.42, 1.6, 0.55), tone(ms(90), 96, 0.4, "sine", 1.8)))
# 打不过：低沉的嗡嗡两声
write("sfx_fail", seq(tone(ms(120), 118, 0.32, "square", 1.2), tone(ms(180), 96, 0.3, "square", 1.1)))
# 胜利：三音上行
write("sfx_win", seq(tone(ms(80), 523, 0.3, "sine", 1.2), tone(ms(80), 659, 0.3, "sine", 1.2),
                    tone(ms(160), 784, 0.32, "sine", 1.0)))
# 翻页：短促轻点
write("sfx_page", tone(ms(45), 1500, 0.22, "sine", 2.0))
