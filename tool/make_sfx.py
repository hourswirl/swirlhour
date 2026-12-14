"""Swirl Hour - synthesises every sound in docs/DESIGN_LANGUAGE.md "Sound style".

No samples, no licences: plucks, pops, bells and squishes built from sine
partials and filtered noise with numpy. Soft and sugary, never harsh.

Run:  python tool/make_sfx.py      -> assets/sfx/*.wav

- Effects: 44.1 kHz, 16-bit mono.
- pipe_*.wav: 0.5 s stereo beds, built in the frequency domain so they are
  exactly periodic (seamless loops), panned left / right / centre.
- music_*.wav: 16-bar loops at 22.05 kHz mono. Note tails that run past the
  end are wrapped onto the start, so the loop point is seamless.
- Every file is peak-normalised to -3 dBFS.
"""
import math
import os
import wave

import numpy as np

SR = 44100
MUSIC_SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'sfx')
PEAK = 10 ** (-3 / 20)  # -3 dBFS
RNG = np.random.default_rng(20261204)


# ---- output ---------------------------------------------------------------
def write(name, x, sr=SR):
    os.makedirs(OUT, exist_ok=True)
    x = np.asarray(x, np.float64)
    x = x - (x.mean(axis=0) if x.ndim == 2 else x.mean())  # no DC
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * PEAK
    if not (name.startswith('pipe_') or name.startswith('music_')):
        n = min(len(x), int(0.012 * sr))  # one-shots end softly at zero
        x[-n:] *= np.linspace(1, 0, n)
        m = min(len(x), int(0.003 * sr))  # and start at zero
        x[:m] *= np.linspace(0, 1, m)
    pcm = np.clip(np.round(x * 32767), -32768, 32767).astype('<i2')
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    print(f'{name + ".wav":20s} {len(pcm) / sr:5.2f} s  {"stereo" if ch == 2 else "mono"}  {sr} Hz')


# ---- building blocks --------------------------------------------------------
def t_axis(dur, sr=SR):
    return np.arange(int(dur * sr)) / sr


def env(t, attack=0.004, decay=6.0):
    return np.minimum(1.0, t / attack) * np.exp(-decay * t)


def tone(freq, dur, partials=((1, 1.0),), decay=6.0, attack=0.004, sr=SR, vib=0.0, vib_rate=5.0):
    t = t_axis(dur, sr)
    out = np.zeros_like(t)
    ph = 2 * np.pi * freq * (t + vib * np.sin(2 * np.pi * vib_rate * t) / (2 * np.pi * vib_rate))
    for m, a in partials:
        d = decay * (1 + 0.6 * (m - 1)) if m > 1 else decay  # higher partials die sooner
        out += a * np.sin(ph * m) * np.exp(-d * t)
    return out * np.minimum(1.0, t / attack)


def pluck(freq, dur=0.5, decay=7.0, sr=SR, bright=0.35):
    return tone(freq, dur, ((1, 1.0), (2, bright), (3, bright * 0.35)), decay, 0.003, sr)


def marimba(freq, dur=0.6, sr=SR):
    return tone(freq, dur, ((1, 1.0), (3.93, 0.22), (9.2, 0.04)), 7.5, 0.002, sr)


def bell(freq, dur=1.2, decay=3.5, sr=SR):
    return tone(freq, dur, ((1, 1.0), (2.0, 0.45), (2.76, 0.3), (5.4, 0.12), (8.9, 0.04)), decay, 0.002, sr)


def glass(freq, dur=0.7, sr=SR):
    """A small glass plink: bright inharmonic partials, quick sparkle."""
    return tone(freq, dur, ((1, 1.0), (2.32, 0.5), (4.25, 0.28), (6.63, 0.12)), 9.0, 0.001, sr)


def sweep(f0, f1, dur, shape=1.0, sr=SR, partials=((1, 1.0),)):
    t = t_axis(dur, sr)
    u = (t / dur) ** shape
    f = f0 + (f1 - f0) * u
    ph = 2 * np.pi * np.cumsum(f) / sr
    return sum(a * np.sin(ph * m) for m, a in partials)


def band_noise(dur, lo, hi, sr=SR, periodic=False, n=None):
    """Noise filtered to [lo, hi] Hz with soft edges (FFT domain). With
    periodic=True the result loops seamlessly."""
    n = n or int(dur * sr)
    spec = RNG.normal(size=n // 2 + 1) + 1j * RNG.normal(size=n // 2 + 1)
    f = np.fft.rfftfreq(n, 1 / sr)
    shape = 1 / (1 + ((lo / np.maximum(f, 1)) ** 4)) * 1 / (1 + (f / hi) ** 4)
    x = np.fft.irfft(spec * shape, n)
    return x / (np.max(np.abs(x)) or 1)


def lowpass(x, cutoff, sr=SR):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / sr)
    return np.fft.irfft(X / (1 + (f / cutoff) ** 4), len(x))


def mix(*parts, sr=SR):
    """parts: (offset_s, samples[, gain])"""
    n = max(int(p[0] * sr) + len(p[1]) for p in parts)
    out = np.zeros(n)
    for p in parts:
        k = int(p[0] * sr)
        g = p[2] if len(p) > 2 else 1.0
        out[k:k + len(p[1])] += g * p[1]
    return out


def fade_out(x, dur=0.02, sr=SR):
    n = min(len(x), int(dur * sr))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    return x


def note(name):
    """'C5' -> Hz"""
    names = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
    semis = names[name[0]]
    rest = name[1:]
    if rest.startswith('#'):
        semis += 1
        rest = rest[1:]
    elif rest.startswith('b'):
        semis -= 1
        rest = rest[1:]
    midi = 12 * (int(rest) + 1) + semis
    return 440.0 * 2 ** ((midi - 69) / 12)


# ---- effects ----------------------------------------------------------------
def pipe_bed(lo, hi, wobble_hz, pan):
    """0.5 s seamless squish bed: periodic band noise, gentle periodic wobble."""
    n = int(0.5 * SR)
    base = band_noise(0, lo, hi, n=n, periodic=True)
    body = band_noise(0, lo * 0.5, lo * 1.6, n=n, periodic=True) * 0.6
    t = np.arange(n) / SR
    # wobble frequency is a whole number of cycles per 0.5 s -> seamless
    am = 0.72 + 0.28 * np.sin(2 * np.pi * wobble_hz * t) * np.sin(2 * np.pi * 2 * t) ** 2
    x = (base + body) * am
    left, right = (1.0, 0.38) if pan < 0 else (0.38, 1.0) if pan > 0 else (0.85, 0.85)
    return np.stack([x * left, x * right], axis=1)


def effects():
    write('pipe_left', pipe_bed(700, 2600, 6, -1))
    write('pipe_right', pipe_bed(520, 2000, 8, 1))
    write('pipe_cream', pipe_bed(380, 1500, 4, 0))

    write('neat', mix((0, pluck(note('E6'), 0.35, 9)), (0.07, pluck(note('B6'), 0.5, 7)),
                      (0.07, glass(note('B7'), 0.3), 0.15)))
    write('fine', pluck(note('G5'), 0.35, 10, bright=0.2))
    # low bloop: a rounded downward sweep with a bubble wobble
    t = t_axis(0.3)
    blob = sweep(320, 130, 0.3, 0.6, partials=((1, 1.0), (2, 0.15))) * env(t, 0.006, 9)
    write('blob', blob * (1 + 0.25 * np.sin(2 * np.pi * 22 * t)))
    # soft squelch: filtered noise with a falling formant
    t = t_axis(0.28)
    sq = band_noise(0.28, 300, 1400) * env(t, 0.01, 10)
    sq = sq * (0.6 + 0.4 * np.sin(2 * np.pi * (14 - 30 * t) * t))
    write('smudge', lowpass(sq, 1200) + 0.4 * sweep(240, 110, 0.28) * env(t, 0.01, 12))
    write('bell', mix((0, bell(note('E6'), 1.4, 3.2)), (0, bell(note('E7'), 0.6, 6), 0.12)))
    # rising sparkle glissando
    notes = ['C6', 'D6', 'E6', 'G6', 'A6', 'C7', 'D7', 'E7', 'G7']
    parts = [(i * 0.045, glass(note(n), 0.5), 0.8) for i, n in enumerate(notes)]
    sh = band_noise(0.7, 4000, 9000) * env(t_axis(0.7), 0.25, 4) * 0.12
    write('sugar_rush', mix(*parts, (0, sh)))
    write('cherry', mix((0, bell(note('A6'), 0.8, 5)), (0.06, bell(note('E7'), 0.8, 5), 0.7)))
    # pop: fast downward sine with a tiny breath of noise
    t = t_axis(0.12)
    pop = sweep(900, 260, 0.12, 0.4) * env(t, 0.002, 30) + band_noise(0.12, 800, 3000) * env(t, 0.001, 70) * 0.25
    write('swirl', pop)
    # tip-jar plink (glass, no coins): two little glass notes
    write('tips', mix((0, glass(note('C7'), 0.6)), (0.09, glass(note('G7'), 0.7), 0.7),
                      (0.0, band_noise(0.04, 3000, 8000) * env(t_axis(0.04), 0.001, 90) * 0.15)))
    # jaunty fanfare (swung marimba arpeggio + a final chord)
    seq = [('C5', 0), ('E5', 0.13), ('G5', 0.21), ('C6', 0.34)]
    parts = [(o, marimba(note(n), 0.5)) for n, o in seq]
    parts += [(0.52, marimba(note(n), 1.0), 0.8) for n in ('C5', 'E5', 'G5', 'C6')]
    parts += [(0.52, bell(note('C7'), 0.9, 4), 0.15)]
    write('order_up', mix(*parts))
    # gentle descending wah-wah
    parts = []
    for i, (n, d) in enumerate((('G4', 0.26), ('F#4', 0.26), ('F4', 0.26), ('E4', 0.75))):
        tt = t_axis(d)
        f = note(n)
        x = tone(f, d, ((1, 1.0), (2, 0.4), (3, 0.18)), 1.5, 0.02, vib=0.004 if i == 3 else 0.0, vib_rate=6)
        wah = 0.55 + 0.45 * np.sin(np.pi * np.minimum(tt / d, 1))
        parts.append((i * 0.27, fade_out(lowpass(x * wah, 1400), 0.05), 0.9))
    write('slump', mix(*parts))
    write('tick', tone(1250, 0.07, ((1, 1.0), (2.7, 0.35)), 60, 0.0008))
    write('time_add', sweep(620, 1480, 0.13, 0.8, partials=((1, 1.0), (2, 0.2))) * env(t_axis(0.13), 0.004, 14))
    # closing: door bell jingle + wooden sign flip
    t = t_axis(0.12)
    flip = (band_noise(0.12, 200, 900) * env(t, 0.003, 30) + tone(180, 0.12, ((1, 1), (2.4, 0.3)), 30)) * 0.8
    write('closing', mix((0, bell(note('A6'), 1.0, 4.5)), (0.09, bell(note('E6'), 1.0, 4.5), 0.8),
                         (0.18, bell(note('A6'), 0.8, 5), 0.6), (0.62, flip), (0.74, flip, 0.7)))
    write('ui_tap', mix((0, pluck(note('A5'), 0.12, 30, bright=0.15)),
                        (0, band_noise(0.02, 1500, 5000) * env(t_axis(0.02), 0.001, 150) * 0.12)))
    write('unlock', mix((0, marimba(note('G5'), 0.5)), (0.11, marimba(note('D6'), 0.5)),
                        (0.22, bell(note('G6'), 0.9, 4), 0.7)))
    write('buy', mix((0, glass(note('E6'), 0.4)), (0.07, glass(note('B6'), 0.5)), (0.16, bell(note('E7'), 0.7, 5), 0.5)))
    # countdown (3-2-1, then go)
    write('countdown_tick', mix((0, marimba(note('G5'), 0.3)), (0, tone(1250, 0.05, ((1, 1.0),), 70), 0.25)))
    write('countdown_go', mix((0, marimba(note('C6'), 0.7)), (0, marimba(note('E6'), 0.7), 0.8),
                              (0, marimba(note('G6'), 0.7), 0.7), (0.02, bell(note('C7'), 0.8, 4), 0.25)))
    # ribbon earned: a rosette pop + bright triad
    write('ribbon', mix((0, pop * 0.8), (0.06, bell(note('E6'), 0.9, 4)), (0.13, bell(note('G6'), 0.9, 4), 0.8),
                        (0.2, bell(note('C7'), 1.0, 3.5), 0.7)))
    # new best: ascending sparkle with a held chord
    parts = [(i * 0.07, marimba(note(n), 0.5)) for i, n in enumerate(('C6', 'E6', 'G6', 'C7'))]
    parts += [(0.3, bell(note(n), 1.2, 3), 0.4) for n in ('C6', 'E6', 'G6')]
    parts += [(0.3 + i * 0.05, glass(note(n), 0.5), 0.3) for i, n in enumerate(('E7', 'G7', 'C8'))]
    write('new_best', mix(*parts))


# ---- music ------------------------------------------------------------------
SCALE = {'C': ['C', 'D', 'E', 'F', 'G', 'A', 'B'], 'G': ['G', 'A', 'B', 'C', 'D', 'E', 'F#']}


def chord_tones(key, degree):
    sc = SCALE[key]
    return [sc[(degree + i) % 7] for i in (0, 2, 4)]


def render_loop(bpm, key, prog, lead_rhythm, bass_pattern, hat_pattern, seed, swing=0.6, octave_lead=5,
                lead_density=0.85):
    sr = MUSIC_SR
    beats = 64
    total = int(round(beats * 60 / bpm * sr))  # exact sample length of 16 bars
    beat = total / beats
    out = np.zeros(total + 4 * sr)
    rng = np.random.default_rng(seed)

    def at(b):
        """beat position (swung eighths) -> sample index"""
        whole = math.floor(b)
        frac = b - whole
        if abs(frac - 0.5) < 1e-6:
            frac = swing
        elif abs(frac - 0.25) < 1e-6:
            frac = swing / 2
        elif abs(frac - 0.75) < 1e-6:
            frac = swing + (1 - swing) / 2
        return int(round((whole + frac) * beat))

    def add(b, x, g=1.0):
        k = at(b)
        out[k:k + len(x)] += g * x

    sc = SCALE[key]
    # melody: phrase A (bars 1-4) repeated with variation, B in bars 9-12
    motif_cache = {}
    deg = 2
    for bar in range(16):
        chord = prog[bar]
        ct = chord_tones(key, chord)
        # bass
        for bb, which, g in bass_pattern:
            nm = ct[0] if which == 0 else ct[2] if which == 2 else sc[(chord + 1) % 7]
            oc = 2 if sc.index(nm) >= sc.index(ct[0]) or which == 0 else 3
            f = note(nm + str(3 if key == 'C' else 2)) if which == 0 else note(nm + '3')
            add(bar * 4 + bb, pluck(f, 0.5, 6, MUSIC_SR, bright=0.5), 0.55 * g)
        # hats (brushed: band noise, soft)
        for hb, g in hat_pattern:
            hn = band_noise(0.08, 5000, 10000, sr=sr) * env(t_axis(0.08, sr), 0.004, 40)
            add(bar * 4 + hb, hn, 0.09 * g)
        # lead (marimba), phrase-based so it repeats like a tune
        phrase = bar % 8 if bar < 8 else (bar % 4) + 8
        key_ = (phrase, chord)
        if key_ not in motif_cache:
            notes = []
            for rb in lead_rhythm:
                if rng.random() > lead_density and rb != 0:
                    continue
                if rb in (0, 2) or rng.random() < 0.55:
                    target = rng.choice(ct)
                    deg = sc.index(target) + (7 if deg >= 7 and rng.random() < 0.6 else 0)
                else:
                    deg = int(np.clip(deg + rng.choice([-1, 1, 1, 2, -2]), 0, 11))
                notes.append((rb, deg))
            motif_cache[key_] = notes
        for rb, d in motif_cache[key_]:
            nm = sc[d % 7] + str(octave_lead + d // 7)
            add(bar * 4 + rb, marimba(note(nm), 0.55, MUSIC_SR), 0.32)
        # bar 16: a little pickup bell so the loop rolls over
        if bar == 15:
            add(bar * 4 + 3.5, bell(note(sc[4] + '6'), 0.5, 6, sr), 0.08)
    # wrap tails onto the start -> seamless loop
    loop = out[:total].copy()
    tail = out[total:]
    loop[:len(tail)] += tail
    return loop


def music():
    # Shop: C major, ~112 BPM, relaxed swing
    prog_shop = [0, 5, 3, 4, 0, 5, 1, 4, 3, 4, 2, 5, 1, 4, 0, 4]
    write('music_shop', render_loop(
        112, 'C', prog_shop,
        lead_rhythm=[0, 1, 1.5, 2, 3, 3.5],
        bass_pattern=[(0, 0, 1.0), (1.5, 2, 0.6), (2, 0, 0.8), (3.5, 2, 0.5)],
        hat_pattern=[(0.5, 1.0), (1.5, 0.7), (2.5, 1.0), (3.5, 0.7), (1, 0.4), (3, 0.4)],
        seed=7, swing=0.62, octave_lead=5, lead_density=0.8), sr=MUSIC_SR)
    # Lunch Rush: G major, ~132 BPM, busier
    prog_rush = [0, 3, 4, 0, 5, 3, 1, 4, 0, 3, 4, 5, 3, 4, 0, 4]
    write('music_rush', render_loop(
        132, 'G', prog_rush,
        lead_rhythm=[0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5],
        bass_pattern=[(0, 0, 1.0), (0.5, 2, 0.5), (1, 0, 0.7), (1.5, 2, 0.5), (2, 0, 0.9), (2.5, 1, 0.5),
                      (3, 2, 0.7), (3.5, 1, 0.5)],
        hat_pattern=[(x / 4, 1.0 if x % 2 == 0 else 0.55) for x in range(16)],
        seed=11, swing=0.58, octave_lead=5, lead_density=0.9), sr=MUSIC_SR)


if __name__ == '__main__':
    effects()
    music()
