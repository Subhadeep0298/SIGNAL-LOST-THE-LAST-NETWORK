"""Procedurally generates every sound effect, ambience loop and music track.
Run: python3 tools/gen_audio.py  (writes assets/audio/*.wav, 22.05 kHz mono)."""
import numpy as np, wave, os, sys

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(312)

def t(d): return np.arange(int(SR * d)) / SR

def save(name, x, peak=0.9):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(data.tobytes())

def env(n, a=0.005, r=0.1, sustain=1.0):
    e = np.ones(n) * sustain
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    e[:na] = np.linspace(0, 1, na) * (1 if sustain == 1.0 else 1)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e

def expdecay(n, tau):
    return np.exp(-np.arange(n) / (tau * SR))

def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x); acc = 0.0
    for i in range(len(x)):
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y

def lowpass_fast(x, cutoff, passes=1):
    # FFT brick-ish low pass (fast for long signals)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / (1 + (f / cutoff) ** (2 * passes))
    return np.fft.irfft(X, len(x))

def highpass_fast(x, cutoff):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= (f / cutoff) ** 2 / (1 + (f / cutoff) ** 2)
    return np.fft.irfft(X, len(x))

def bandpass_fast(x, lo, hi):
    return lowpass_fast(highpass_fast(x, lo), hi, 2)

def noise(d): return rng.uniform(-1, 1, int(SR * d))

def reverb(x, mix=0.25, decay=0.5):
    out = np.copy(x)
    for d, g in [(0.029, 0.7), (0.037, 0.65), (0.041, 0.6), (0.053, 0.55)]:
        n = int(d * SR); buf = np.zeros(len(x) + n)
        y = np.zeros(len(x))
        # comb filter via FFT-free recursion on blocks
        for i in range(len(x)):
            v = x[i] + (y[i - n] * g * decay * 1.4 if i >= n else 0.0)
            y[i] = v
        out += y * mix / 4
    return out

def loopify(x, fade=1.0):
    n = int(fade * SR)
    head, tail = x[:n], x[-n:]
    w = np.linspace(0, 1, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1 - w)
    return x

# ---------------------------------------------------------------- SFX
def sfx():
    n = t(0.05)
    save("ui_click", np.sin(2 * np.pi * 2200 * n) * expdecay(len(n), 0.008) + noise(0.05) * expdecay(len(n), 0.003) * 0.3, 0.5)
    n = t(0.18)
    f = np.linspace(500, 1100, len(n))
    save("ui_open", np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(n), 0.01, 0.1) * 0.6, 0.45)
    f = np.linspace(1000, 450, len(n))
    save("ui_close", np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(n), 0.01, 0.1) * 0.6, 0.4)
    n = t(0.25)
    save("pickup", (np.sin(2 * np.pi * 880 * n) + 0.6 * np.sin(2 * np.pi * 1320 * n)) * expdecay(len(n), 0.08), 0.5)
    # Container: creak + thud
    n = t(0.6)
    creak = np.sin(2 * np.pi * np.cumsum(180 + 60 * np.sin(2 * np.pi * 7 * n)) / SR) * env(len(n), 0.05, 0.3) * 0.4
    thud = lowpass_fast(noise(0.6), 200) * expdecay(len(n), 0.06) * 3
    save("container_open", creak + thud, 0.6)
    # Footsteps
    n = t(0.12)
    step = lowpass_fast(noise(0.12), 900) * expdecay(len(n), 0.025) * 2 + np.sin(2 * np.pi * 90 * n) * expdecay(len(n), 0.02)
    save("footstep", step, 0.5)
    wet = step * 0.7 + bandpass_fast(noise(0.12), 1500, 5000) * expdecay(len(n), 0.04) * 0.8
    save("footstep_wet", wet, 0.5)
    # Solder hiss
    n = t(0.4)
    save("solder", bandpass_fast(noise(0.4), 2500, 8000) * env(len(n), 0.02, 0.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 13 * n)), 0.35)
    # Relay click
    n = t(0.08)
    save("relay_click", (noise(0.08) * expdecay(len(n), 0.004) + np.sin(2 * np.pi * 1800 * n) * expdecay(len(n), 0.01) * 0.5), 0.6)
    # Power on / off (rising/falling hum with transformer buzz)
    n = t(1.2)
    f = np.linspace(40, 120, len(n))
    ph = np.cumsum(f) / SR
    hum = (np.sin(2 * np.pi * ph) + 0.5 * np.sin(4 * np.pi * ph) + 0.3 * np.sign(np.sin(6 * np.pi * ph)) * 0.3)
    save("power_on", hum * env(len(n), 0.3, 0.5), 0.6)
    f = np.linspace(120, 30, len(n))
    ph = np.cumsum(f) / SR
    save("power_off", (np.sin(2 * np.pi * ph) + 0.5 * np.sin(4 * np.pi * ph)) * env(len(n), 0.01, 0.8), 0.55)
    # Beeps
    n = t(0.22)
    ok = np.concatenate([np.sin(2 * np.pi * 1046 * t(0.09)) * env(int(0.09 * SR), 0.005, 0.03), np.zeros(int(0.02 * SR)), np.sin(2 * np.pi * 1568 * t(0.11)) * env(int(0.11 * SR), 0.005, 0.05)])
    save("beep_ok", ok, 0.45)
    err = np.sign(np.sin(2 * np.pi * 180 * t(0.35))) * env(int(0.35 * SR), 0.005, 0.1) * 0.5
    save("beep_err", lowpass_fast(err, 1500), 0.45)
    # Signal lock: rising sweep into steady tone
    n = t(0.7)
    f = np.concatenate([np.linspace(400, 1200, int(0.3 * SR)), np.full(len(n) - int(0.3 * SR), 1200)])
    save("signal_lock", np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(n), 0.01, 0.2) + 0.15 * noise(0.7) * expdecay(len(n), 0.2), 0.5)
    n = t(0.06)
    save("scan_tick", bandpass_fast(noise(0.06), 1000, 4000) * expdecay(len(n), 0.01), 0.4)
    # Spark / short circuit
    n = t(0.5)
    crackle = noise(0.5) * (rng.uniform(0, 1, len(n)) > 0.85) * expdecay(len(n), 0.12)
    save("spark", highpass_fast(crackle, 1500) + 0.3 * np.sin(2 * np.pi * 120 * n) * expdecay(len(n), 0.1), 0.7)
    # Chimes
    def chime(freqs, step=0.11, tail=1.0):
        total = int((len(freqs) * step + tail) * SR)
        out = np.zeros(total)
        for i, fr in enumerate(freqs):
            s = int(i * step * SR)
            nn = np.arange(total - s) / SR
            out[s:] += (np.sin(2 * np.pi * fr * nn) + 0.3 * np.sin(2 * np.pi * fr * 2 * nn)) * np.exp(-nn / 0.5)
        return out
    save("research_complete", chime([659, 880, 1175]), 0.45)
    save("quest_complete", chime([523, 659, 784, 1046], 0.13, 1.4), 0.5)
    # Thunder
    n = t(3.5)
    th = lowpass_fast(noise(3.5), 120, 2) * (expdecay(len(n), 1.0) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 1.3 * n))))
    th[: int(0.05 * SR)] *= np.linspace(0, 1, int(0.05 * SR))
    save("thunder", th + lowpass_fast(noise(3.5), 900) * expdecay(len(n), 0.15) * 0.4, 0.85)
    # Radio static burst
    n = t(0.5)
    save("radio_static", bandpass_fast(noise(0.5), 400, 4000) * env(len(n), 0.02, 0.2), 0.4)

# ---------------------------------------------------------------- ambience
def ambience():
    d = 12.0
    n = t(d)
    rain = bandpass_fast(noise(d), 800, 7000) * 0.7 + lowpass_fast(noise(d), 400) * 0.6
    drops = (rng.uniform(0, 1, len(n)) > 0.9985) * rng.uniform(0.3, 1, len(n))
    drops = np.convolve(drops, np.sin(2 * np.pi * 2500 * t(0.01)) * expdecay(int(0.01 * SR), 0.002), "same")
    save("rain_loop", loopify(rain + drops * 0.5, 1.0), 0.6)
    wind = lowpass_fast(noise(d), 500) * (0.6 + 0.4 * np.sin(2 * np.pi * n / 6.0 + 1.0)) + bandpass_fast(noise(d), 600, 1400) * 0.15 * (0.5 + 0.5 * np.sin(2 * np.pi * n / 4.0))
    save("wind_loop", loopify(wind, 1.0), 0.5)
    hum = (np.sin(2 * np.pi * 50 * n) * 0.6 + np.sin(2 * np.pi * 100 * n) * 0.35 + np.sin(2 * np.pi * 150 * n) * 0.15
           + bandpass_fast(noise(d), 2000, 6000) * 0.04 + lowpass_fast(noise(d), 150) * 0.2)
    save("workshop_hum", loopify(hum, 1.0), 0.4)
    drone = lowpass_fast(noise(d), 180, 2) * 1.0 + np.sin(2 * np.pi * 55 * n) * 0.1 * (0.5 + 0.5 * np.sin(2 * np.pi * n / 12))
    save("street_drone", loopify(drone, 1.0), 0.45)

# ---------------------------------------------------------------- music
def note(midi): return 440.0 * 2 ** ((midi - 69) / 12)

def pad_voice(f, dur, detune=0.004, harmonics=6):
    n = t(dur)
    out = np.zeros(len(n))
    for det in (-detune, 0.0, detune):
        ff = f * (1 + det)
        for h in range(1, harmonics + 1):
            out += np.sin(2 * np.pi * ff * h * n + rng.uniform(0, 6.28)) / (h ** 1.3)
    return out

def music(name, chords, bar=6.0, bpm_pluck=0.0, pluck_scale=None, bass=True, brightness=900, seed=1):
    global rng
    rng = np.random.default_rng(seed)
    total = int(bar * len(chords) * SR) + int(2 * SR)
    out = np.zeros(total)
    for ci, ch in enumerate(chords):
        start = int(ci * bar * SR)
        dur = bar + 2.0
        seg = np.zeros(int(dur * SR))
        for m in ch:
            seg += pad_voice(note(m), dur) * 0.25
        e = np.ones(len(seg))
        a = int(1.5 * SR); r = int(2.5 * SR)
        e[:a] = np.linspace(0, 1, a); e[-r:] = np.linspace(1, 0, r)
        seg *= e
        if bass:
            seg += np.sin(2 * np.pi * note(ch[0] - 12) * t(dur)) * 0.35 * e
        end = min(start + len(seg), total)
        out[start:end] += seg[: end - start]
    out = lowpass_fast(out, brightness, 2)
    if pluck_scale:
        step = 60.0 / bpm_pluck
        k = 0
        tt = 0.0
        while tt < bar * len(chords):
            if rng.uniform() < 0.55:
                ch = chords[int(tt / bar) % len(chords)]
                m = rng.choice(pluck_scale) + 12
                nn = t(1.6)
                pl = (np.sin(2 * np.pi * note(m) * nn) + 0.25 * np.sin(2 * np.pi * note(m) * 3 * nn)) * np.exp(-nn / 0.45) * 0.22
                s = int(tt * SR)
                e2 = min(s + len(pl), total)
                out[s:e2] += pl[: e2 - s]
            tt += step
            k += 1
    # Simple stereo-less echo for space
    delay = int(0.38 * SR)
    echo = np.zeros_like(out)
    echo[delay:] = out[:-delay] * 0.35
    out = out + echo
    # Wrap the 2 s tail onto the start for a seamless loop
    loop_len = int(bar * len(chords) * SR)
    tail = out[loop_len:]
    out = out[:loop_len]
    out[: len(tail)] += tail
    save(name, out, 0.55)

if __name__ == "__main__":
    sfx()
    ambience()
    # Workshop: warm, hopeful minor-to-major colour (A minor / F / C / G)
    music("music_workshop", [[57, 60, 64, 67], [53, 57, 60, 64], [48, 55, 60, 64], [55, 59, 62, 67]], 7.0, 70, [57, 60, 62, 64, 67, 69], True, 1100, 3)
    # Exploration: darker, suspenseful (D minor, Bb, Gm, A sus)
    music("music_explore", [[50, 53, 57, 62], [46, 50, 53, 58], [43, 50, 55, 58], [45, 50, 52, 57]], 8.0, 50, [62, 65, 69, 70], True, 700, 5)
    # Story: emotional, slow (E minor, C, G, D)
    music("music_story", [[52, 55, 59, 64], [48, 52, 55, 60], [43, 50, 55, 59], [50, 54, 57, 62]], 8.0, 80, [64, 67, 71, 74, 76], True, 1300, 7)
    print("audio done")
