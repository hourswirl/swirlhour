"""Swirl Hour rules prototype: composer, scorer, live-run points, simulated thumbs.

The Dart engine (lib/engine/) must match this file constant-for-constant:
RNG, seeds, composer steps, scoring windows, points, flow, Sugar Rush,
slump and the Lunch Rush clock.

Run: python pipe_sim.py             -> per-order table for three bot skills
     python pipe_sim.py --all       -> every table; writes results.txt
     python pipe_sim.py --export    -> writes fixtures.json for the Dart tests
     python pipe_sim.py --search    -> re-runs the per-order seed search
                                       (prints a new SEED_BUMP table)
"""
import json
import math
import sys
from multiprocessing import Pool

M32 = 0xFFFFFFFF


# ---------------------------------------------------------------- RNG
def imul32(a, b):
    """Low 32 bits of a*b for unsigned 32-bit a and b, done in 16-bit halves.
    Every partial product stays below 2^53, so a JS-double (web) build gets
    the same bits as a 64-bit (Android) build. Dart uses this exact form."""
    a &= M32
    b &= M32
    ah, al = a >> 16, a & 0xFFFF
    bh, bl = b >> 16, b & 0xFFFF
    return (al * bl + ((((ah * bl) + (al * bh)) & 0xFFFF) << 16)) & M32


class Mulberry32:
    def __init__(self, seed):
        self.a = seed & M32

    def next(self):  # float in [0,1)
        self.a = (self.a + 0x6D2B79F5) & M32
        t = self.a
        t = imul32(t ^ (t >> 15), t | 1)
        t ^= (t + imul32(t ^ (t >> 7), t | 61)) & M32
        return ((t ^ (t >> 14)) & M32) / 4294967296.0

    def range(self, lo, hi):
        return lo + (hi - lo) * self.next()

    def chance(self, p):
        return self.next() < p

    def gauss(self):  # bots only; the game never needs it
        u = max(self.next(), 1e-9)
        v = self.next()
        return math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * v)


def round_half_away(v):
    """Dart's double.round(): nearest integer, halves away from zero."""
    a = abs(v)
    f = math.floor(a)
    r = f + 1 if a - f >= 0.5 else f
    return int(math.copysign(r, v))


def r3(x):
    """Times are rounded to 3 decimals: (x * 1000).round() / 1000 in Dart."""
    return round_half_away(x * 1000) / 1000


# ---------------------------------------------------------------- constants
PINK, MINT, CREAM = 1, 2, 3       # cream = both thumbs
GRACE = 0.09                      # seconds forgiven at each mark edge
DOT_CORE = 0.06                   # dots: core = midpoint +- 0.03 s
DOT_LENGTH = 0.16
PERFECT_COV, GOOD_COV = 0.90, 0.60
SMEAR_OK = 0.06                   # seconds of piping allowed inside a gap core
STAR3, STAR2, STAR1 = 0.94, 0.80, 0.62   # swirls
SLUMP_SHARE, SLUMP_MIN = 0.22, 4  # slips (blob or smudge) that make the cake slump
SUGAR_RUSH_STREAK = 8
SUGAR_RUSH_SECONDS = 6.0
LEAD_IN = 1.6                     # seconds of plain cake before the first mark
BELL_REST = 1.0                   # gap left around a bag-swap bell
FINISH_DELAY = 0.6                # the run ends 0.6 s after the last mark ends

NEAT_POINTS, FINE_POINTS, BLOB_POINTS = 100, 50, 0
SMUDGE_POINTS = -25               # flat, never multiplied
GOLDEN_BONUS = 150                # added to a golden mark's base when Neat
FLOW_CAP = 20                     # multiplier = (20 + min(flow, 20)) / 20

# Lunch Rush
RUSH_CLOCK = 30.0
RUSH_HANDOFF = 0.8
SLUMP_ANIM = 0.9
RUSH_BASE_SECONDS, RUSH_ACC_SECONDS = 1.75, 9.0   # a served cake adds 1.75 + 9 x accuracy seconds
RUSH_SP_STEP, RUSH_SP_CAP = 0.045, 1.9
RUSH_GAP_MIN_FLOOR, RUSH_GAP_MAX_FLOOR = 0.22, 0.3

NEAT, FINE, BLOB, SMUDGE = "neat", "fine", "blob", "smudge"


# ---------------------------------------------------------------- composer
def compose(seed, d):
    """Answer-first: the target pattern IS the answer, built inside human
    timing limits. d = dials dict. Returns (marks, bells) where a mark is
    (t0, t1, frosting, kind, golden) in seconds and bells are bag-swap times."""
    rng = Mulberry32(seed)
    t = LEAD_IN
    segs = []
    end = LEAD_IN + d["length"]
    # bells: planned at even fractions of the length; when the composer
    # passes one it leaves a BELL_REST gap and rings in its middle.
    bell_plan = [LEAD_IN + d["length"] * (i + 1) / (d["swaps"] + 1) for i in range(d["swaps"])]
    swaps = []
    while True:
        if bell_plan and t >= bell_plan[0]:
            bell_plan.pop(0)
            swaps.append(r3(t + BELL_REST / 2))
            t += BELL_REST
            continue
        speed_mul = 1.0 + d["ramp"] * (t - LEAD_IN) / d["length"]
        if rng.chance(d["dot"]):
            kind, dur = "dot", DOT_LENGTH
            colour = PINK if rng.chance(0.5) else MINT
        else:
            kind = "band"
            dur = rng.range(d["band_min"], d["band_max"]) / speed_mul
            r = rng.next()
            colour = CREAM if r < d["cream"] else (PINK if r < d["cream"] + (1 - d["cream"]) / 2 else MINT)
        if t + dur > end:
            break
        golden = rng.chance(d["golden"]) and kind == "band"   # the draw happens for dots too
        segs.append((r3(t), r3(t + dur), colour, kind, golden))  # rounded when added
        t += dur                                                 # t itself stays unrounded
        # gapless switch: only drawn when joined > 0 and the mark is a non-cream band
        if d["joined"] > 0 and kind == "band" and colour != CREAM and rng.chance(d["joined"]):
            continue
        t += rng.range(d["gap_min"], d["gap_max"]) / speed_mul
    # a band followed with no gap by the same frosting merges into one band
    merged = []
    for s in segs:
        if merged and abs(merged[-1][1] - s[0]) < 1e-6 and merged[-1][2] == s[2]:
            m = merged.pop()
            merged.append((m[0], s[1], s[2], "band", m[4] or s[4]))
        else:
            merged.append(s)
    return merged, swaps


# ---------------------------------------------------------------- scoring
def core(seg):
    t0, t1, _, kind, _ = seg
    if kind == "dot" or (t1 - t0) < 2 * GRACE + 0.05:
        m = (t0 + t1) / 2
        return m - DOT_CORE / 2, m + DOT_CORE / 2
    return t0 + GRACE, t1 - GRACE


def slump_limit(mark_count):
    return max(SLUMP_MIN, math.ceil(SLUMP_SHARE * mark_count))


def stars_for(acc):
    return 3 if acc >= STAR3 else 2 if acc >= STAR2 else 1 if acc >= STAR1 else 0


def grade_events(segs, piped, dt):
    """Every grade the live run makes, in time order: (time, mark index or -1, grade).
    A mark is graded when the line passes t1 + GRACE, a gap when the line
    passes the end of its core. Samples are taken at the middle of each
    1/120 s step: sample k of a window [a, b) is the piped frosting at
    a + (k + 0.5) * dt."""
    def at(t):
        i = int(t / dt)
        return piped[i] if 0 <= i < len(piped) else 0

    ev = []
    for i, s in enumerate(segs):
        a, b = core(s)
        n = max(1, int((b - a) / dt))
        hit = sum(1 for k in range(n) if at(a + (k + 0.5) * dt) == s[2])
        cov = hit / n
        g = NEAT if cov >= PERFECT_COV else FINE if cov >= GOOD_COV else BLOB
        ev.append((s[1] + GRACE, i, g))
    edges = [(0.0, LEAD_IN)] + [(x[1], y[0]) for x, y in zip(segs, segs[1:])]
    for g0, g1 in edges:
        a, b = g0 + GRACE, g1 - GRACE
        if b - a <= 0.02:
            continue
        n = int((b - a) / dt)
        smear = sum(dt for k in range(n) if at(a + (k + 0.5) * dt) != 0)
        if smear > SMEAR_OK:
            ev.append((b, -1, SMUDGE))
    ev.sort()
    return ev


def play(segs, piped, dt, carry=(0, 0, 0.0)):
    """The live run: grades in time order with points, flow, Sugar Rush and
    the slump. carry = (flow, streak, sugar_left) from the previous Lunch Rush
    cake. A carried Sugar Rush waits through the lead-in and resumes at
    LEAD_IN (Sugar Rush time only runs between LEAD_IN and the cake's end)."""
    flow, streak, sugar_left = carry
    sugar_start, sugar_end = (LEAD_IN, LEAD_IN + sugar_left) if sugar_left > 0 else (0.0, 0.0)
    points = neat = fine = blob = smudge = golden_neat = rushes = slips = 0
    longest = flow
    limit = slump_limit(len(segs))
    slump_time = None
    events = []
    for t, i, g in grade_events(segs, piped, dt):
        active = sugar_start <= t < sugar_end
        if g == SMUDGE:
            gain = SMUDGE_POINTS
        else:
            base = NEAT_POINTS if g == NEAT else FINE_POINTS if g == FINE else BLOB_POINTS
            if g == NEAT and segs[i][4]:
                base += GOLDEN_BONUS
                golden_neat += 1
            # integer maths: base * (1 + 0.05 * min(flowBefore, 20)), rounded down, x2 in Sugar Rush
            gain = base * (FLOW_CAP + min(flow, FLOW_CAP)) // FLOW_CAP * (2 if active else 1)
        points = max(0, points + gain)
        if g == NEAT:
            neat += 1
            flow += 1
            if not active:
                streak += 1
                if streak >= SUGAR_RUSH_STREAK:   # this 8th Neat was not doubled
                    streak = 0
                    rushes += 1
                    sugar_start, sugar_end = t, t + SUGAR_RUSH_SECONDS
        elif g == FINE:
            fine += 1
            if not active:
                streak = 0
        else:
            if g == BLOB:
                blob += 1
            else:
                smudge += 1
            flow = 0
            if not active:
                streak = 0
            slips += 1
        longest = max(longest, flow)
        events.append((t, i, g, gain, points))
        if slips >= limit:
            slump_time = t
            break
    end_time = segs[-1][1] + FINISH_DELAY
    ended = slump_time if slump_time is not None else end_time
    acc = max(0.0, (neat + 0.5 * fine - 0.5 * smudge) / len(segs))
    stars = 0 if slump_time is not None else stars_for(acc)
    return dict(acc=acc, stars=stars, points=points, neat=neat, fine=fine, blob=blob,
                smudge=smudge, golden_neat=golden_neat, rushes=rushes, longest=longest,
                slump_time=slump_time, end_time=end_time,
                last_grade=segs[-1][1] + GRACE,
                carry=(flow, streak, max(0.0, sugar_end - max(ended, sugar_start)) if sugar_end > ended else 0.0),
                events=events)


def score(segs, piped, dt):
    """Offline score of a whole recording (the Dart scoreRecording)."""
    p = play(segs, piped, dt)
    return p["acc"], p["stars"], p


# ---------------------------------------------------------------- simulated thumbs
def bot_pipe(segs, swaps, sigma, chord_lag, misread, seed, dt=1 / 120):
    """A player who reads ahead and presses/releases with Gaussian timing error.
    A cream chord is pressed one thumb first (lag on press) and released one
    thumb first (lag on release); the lone thumb pipes a single colour.
    misread: chance per mark of pressing the wrong bag right after a swap bell."""
    rng = Mulberry32(seed)
    end = segs[-1][1] + 1.0
    piped = [0] * int(end / dt)
    for s in segs:
        t0 = s[0] + rng.gauss() * sigma
        t1 = s[1] + rng.gauss() * sigma
        if s[3] == "dot":
            t1 = t0 + 0.12 + abs(rng.gauss()) * sigma
        colour = s[2]
        recent_swap = any(0 <= s[0] - w < 1.2 for w in swaps)
        if recent_swap and rng.chance(misread):
            colour = MINT if colour == PINK else PINK if colour == MINT else colour
        press_lag = release_lag = 0.0
        lone_out = PINK
        if colour == CREAM:
            press_lag = abs(rng.gauss()) * chord_lag
            release_lag = abs(rng.gauss()) * chord_lag
            lone_out = PINK if rng.chance(0.5) else MINT
        start = t0 + press_lag
        for k in range(max(0, int(t0 / dt)), min(len(piped), int((t1 + release_lag) / dt))):
            tk = k * dt
            piped[k] = PINK if tk < start else colour if tk < t1 else lone_out
    return piped, dt


# ---------------------------------------------------------------- content dials
# 46 cakes in 4 Order Books: 9 / 11 / 12 / 14. Each book's first and last
# dial sets; orders interpolate between them.
BOOKS = [
    dict(name="Birthday Counter", n=9,
         a=dict(length=14, band_min=0.9, band_max=1.6, gap_min=0.55, gap_max=0.9, dot=0.0, cream=0.0, golden=0.0, joined=0.0, swaps=0, ramp=0.0),
         b=dict(length=22, band_min=0.5, band_max=1.0, gap_min=0.3, gap_max=0.5, dot=0.0, cream=0.0, golden=0.05, joined=0.0, swaps=0, ramp=0.0)),
    dict(name="Wedding Tiers", n=11,
         a=dict(length=20, band_min=0.6, band_max=1.1, gap_min=0.34, gap_max=0.55, dot=0.0, cream=0.3, golden=0.05, joined=0.0, swaps=0, ramp=0.15),
         b=dict(length=30, band_min=0.42, band_max=0.85, gap_min=0.24, gap_max=0.42, dot=0.0, cream=0.4, golden=0.08, joined=0.3, swaps=0, ramp=0.45)),
    dict(name="Carnival Stall", n=12,
         a=dict(length=24, band_min=0.6, band_max=1.1, gap_min=0.35, gap_max=0.55, dot=0.2, cream=0.25, golden=0.1, joined=0.15, swaps=0, ramp=0.2),
         b=dict(length=34, band_min=0.45, band_max=0.9, gap_min=0.25, gap_max=0.45, dot=0.35, cream=0.3, golden=0.12, joined=0.3, swaps=0, ramp=0.4)),
    dict(name="Grand Bake Show", n=14,
         a=dict(length=28, band_min=0.55, band_max=1.0, gap_min=0.3, gap_max=0.5, dot=0.25, cream=0.3, golden=0.1, joined=0.25, swaps=1, ramp=0.3),
         b=dict(length=44, band_min=0.42, band_max=0.8, gap_min=0.24, gap_max=0.4, dot=0.35, cream=0.3, golden=0.12, joined=0.35, swaps=3, ramp=0.5)),
]
DIAL_KEYS = ["length", "band_min", "band_max", "gap_min", "gap_max", "dot", "cream", "golden", "joined", "swaps", "ramp"]


def dials(book, i):
    """Exactly a + (b - a) * (i / (n - 1)); swaps rounded half away from zero."""
    a, b, n = book["a"], book["b"], book["n"]
    d = {}
    for k in DIAL_KEYS:
        v = a[k] + (b[k] - a[k]) * (i / (n - 1))
        if k == "swaps":
            d[k] = round_half_away(v)
            assert d[k] == round(v), "a swaps value landed on .5"
        else:
            d[k] = v
    return d


def book_of(order):
    start = 0
    for bi, b in enumerate(BOOKS):
        if order <= start + b["n"]:
            return bi, order - 1 - start
        start += b["n"]
    raise ValueError(order)


def order_dials(order):
    bi, i = book_of(order)
    return dials(BOOKS[bi], i)


# Per-order seed bumps (index 0 = order 1). Found by --search so that each
# bot's measured win and 3-swirl rates fall steadily within each book.
SEED_BUMP = [
    22, 27, 1, 54, 6, 56, 1, 2, 32,  # book 1 (orders 1-9)
    53, 52, 36, 10, 49, 42, 3, 52, 51, 57, 8,  # book 2 (orders 10-20)
    45, 41, 23, 1, 28, 17, 46, 44, 5, 43, 26, 52,  # book 3 (orders 21-32)
    40, 41, 58, 38, 33, 6, 0, 15, 8, 41, 52, 7, 1, 25,  # book 4 (orders 33-46)
]
assert len(SEED_BUMP) == 46


def order_seed(order, bump=None):
    b = SEED_BUMP[order - 1] if bump is None else bump
    return 1000 + order * 7919 + b * 104729


def order_cake(order, bump=None):
    return compose(order_seed(order, bump), order_dials(order))


# Today's Special: book 4, index 4 dials with length 30.
DAILY_BOOK, DAILY_INDEX, DAILY_LENGTH = 3, 4, 30.0


def daily_seed(y, m, d):
    return imul32(y * 10000 + m * 100 + d, 2654435761)


def daily_dials():
    return dict(dials(BOOKS[DAILY_BOOK], DAILY_INDEX), length=DAILY_LENGTH)


# Lunch Rush: short cakes, compressed by sp per cake, gaps floored.
RUSH_BASE = dict(length=8.0, band_min=0.5182, band_max=0.9909, gap_min=0.2955, gap_max=0.4955,
                 dot=0.2818, cream=0.2773, golden=0.1109, joined=0.2318, swaps=0, ramp=0.3091)


def rush_dials(k):
    sp = min(RUSH_SP_CAP, 1 + RUSH_SP_STEP * k)
    b = RUSH_BASE
    return dict(b, band_min=b["band_min"] / sp, band_max=b["band_max"] / sp,
                gap_min=max(RUSH_GAP_MIN_FLOOR, b["gap_min"] / sp),
                gap_max=max(RUSH_GAP_MAX_FLOOR, b["gap_max"] / sp))


def rush_seed(run_seed, k):
    return (run_seed * 131 + k) & M32


# ---------------------------------------------------------------- measuring
SKILLS = {"steady (35ms)": (0.035, 0.02, 0.05), "average (60ms)": (0.06, 0.035, 0.15), "shaky (95ms)": (0.095, 0.05, 0.3)}
RUNS = 40


def measure_cake(args):
    """Bot rates for one cake: per skill (mean acc, win, 3-swirl, sugar per cake, share with sugar)."""
    segs, swaps = args
    perfect = score(segs, *bot_pipe(segs, swaps, 0.0, 0.0, 0.0, 1))
    assert perfect[1] == 3 and perfect[2]["blob"] == 0 and perfect[2]["smudge"] == 0, perfect[:2]
    out = []
    for sg, lag, mis in SKILLS.values():
        runs = [score(segs, *bot_pipe(segs, swaps, sg, lag, mis, r)) for r in range(RUNS)]
        out.append(dict(
            acc=sum(x[0] for x in runs) / RUNS,
            win=sum(1 for x in runs if x[1] >= 1) / RUNS,
            three=sum(1 for x in runs if x[1] == 3) / RUNS,
            sugar=sum(x[2]["rushes"] for x in runs) / RUNS,
            sugar_any=sum(1 for x in runs if x[2]["rushes"] > 0) / RUNS,
            points=sum(x[2]["points"] for x in runs) / RUNS))
    return out


def campaign_rows(pool):
    cakes = [order_cake(n) for n in range(1, 47)]
    return cakes, pool.map(measure_cake, cakes)


def fmt_row(label, n, segs, m):
    cols = " ".join(f"{x['acc']:.2f} w{x['win']:>4.0%} 3*{x['three']:>4.0%}" for x in m)
    return f"{label:18} {n:>3} {len(segs):>4} {segs[-1][1] + FINISH_DELAY:5.1f}  {cols}"


def header():
    return f"{'book':18} {'ord':>3} {'mrk':>4} {'secs':>5}  " + " ".join(f"{k:>18}" for k in SKILLS)


def special_rows(pool):
    cakes = []
    for k in range(30):  # 30 consecutive dates from 2026-12-04
        y, m, d = 2026, 12, 4 + k
        if d > 31:
            y, m, d = 2027, 1, d - 31
        cakes.append(compose(daily_seed(y, m, d), daily_dials()))
    res = pool.map(measure_cake, cakes)
    agg = []
    for b in range(len(SKILLS)):
        agg.append({key: sum(r[b][key] for r in res) / len(res) for key in res[0][b]})
    lens = sorted(c[0][-1][1] + FINISH_DELAY for c in cakes)
    marks = sorted(len(c[0]) for c in cakes)
    return agg, lens, marks


def rush_run(args):
    """One Lunch Rush run, clock rules as GDD §5.2."""
    sg, lag, mis, r = args
    clock, served, k, points, rushes, secs = RUSH_CLOCK, 0, 0, 0, 0, 0.0
    carry = (0, 0, 0.0)
    while k < 400:
        segs, swaps = compose(rush_seed(5000 + r, k), rush_dials(k))
        p = play(segs, *bot_pipe(segs, swaps, sg, lag, mis, r * 7 + k), carry)
        carry = p["carry"]
        if p["slump_time"] is not None:
            # the cake ends at the slump; the clock runs on through the slump
            # animation and the hand-off; a slumped cake adds nothing
            if clock - p["slump_time"] <= 0:
                secs += clock
                break
            clock -= p["slump_time"] + SLUMP_ANIM + RUSH_HANDOFF
            secs += p["slump_time"] + SLUMP_ANIM + RUSH_HANDOFF
        else:
            # the cake counts only if the clock is above 0 when its last mark is graded
            if clock - p["last_grade"] <= 0:
                secs += clock
                break
            clock -= p["last_grade"]
            secs += p["last_grade"]
            if p["stars"] >= 1:
                served += 1
                points += p["points"]
                clock += RUSH_BASE_SECONDS + RUSH_ACC_SECONDS * p["acc"]
            rushes += p["rushes"]
            tail = (p["end_time"] - p["last_grade"]) + RUSH_HANDOFF
            clock -= tail
            secs += tail
        if clock <= 0:
            secs += clock
            break
        k += 1
    return served, points, rushes, secs


def rush_rows(pool):
    rows = []
    for name, (sg, lag, mis) in SKILLS.items():
        res = pool.map(rush_run, [(sg, lag, mis, r) for r in range(60)])
        served = sorted(x[0] for x in res)
        secs = sorted(x[3] for x in res)
        rushes = sorted(x[2] for x in res)
        pts = sorted(x[1] for x in res)
        n = len(res)
        rows.append(f"{name:16} served median {served[n // 2]:>2} (p10 {served[n // 10]:>2}, p90 {served[int(n * 0.9)]:>2})"
                    f"  run {secs[n // 2]:5.0f} s  points median {pts[n // 2]:>6}  Sugar Rushes median {rushes[n // 2]:>2}")
    return rows


def results(pool):
    out = []
    cakes, rows = campaign_rows(pool)
    out.append("Campaign: 40 bot runs per order per skill. Columns: mean accuracy (a slumped cake counts only")
    out.append("the grades made before the slump), win (1+ swirls, no slump), 3 swirls. Seeds: order_seed(n) with SEED_BUMP.")
    out.append("secs = last mark end + 0.6 s finish (the run length).")
    out.append(header())
    for n in range(1, 47):
        bi, _ = book_of(n)
        out.append(fmt_row(BOOKS[bi]["name"], n, cakes[n - 1][0], rows[n - 1]))
    lens = [c[0][-1][1] + FINISH_DELAY for c in cakes]
    out.append(f"Run lengths: {min(lens):.1f}-{max(lens):.1f} s (orders 1-46).")
    out.append("")
    out.append("Sugar Rush per book: mean Sugar Rushes per cake / share of cakes with at least one.")
    out.append(f"{'book':18} " + " ".join(f"{k:>18}" for k in SKILLS))
    start = 0
    for b in BOOKS:
        rs = rows[start:start + b["n"]]
        cols = []
        for s in range(len(SKILLS)):
            mean = sum(r[s]["sugar"] for r in rs) / len(rs)
            share = sum(r[s]["sugar_any"] for r in rs) / len(rs)
            cols.append(f"{mean:5.2f} / {share:4.0%}")
        out.append(f"{b['name']:18} " + " ".join(f"{c:>18}" for c in cols))
        start += b["n"]
    out.append("")
    agg, lens, marks = special_rows(pool)
    out.append("Today's Special (book 4 index 4 dials, length 30): 30 dates from 2026-12-04, 40 runs each.")
    cols = " ".join(f"{x['acc']:.2f} w{x['win']:>4.0%} 3*{x['three']:>4.0%}" for x in agg)
    out.append(f"{'Today' + chr(39) + 's Special':18} {'-':>3} {marks[len(marks) // 2]:>4} {lens[len(lens) // 2]:5.1f}  {cols}")
    out.append(f"  run lengths {lens[0]:.1f}-{lens[-1]:.1f} s; Sugar Rushes per cake: "
               + ", ".join(f"{k.split()[0]} {x['sugar']:.2f}" for k, x in zip(SKILLS, agg)))
    out.append("")
    out.append("Lunch Rush: 60 runs per skill; clock rules as GDD 5.2.")
    out.extend(rush_rows(pool))
    return "\n".join(out)


# ---------------------------------------------------------------- seed search
SEARCH_K = 60     # bumps tried per order
TOL = 0.03        # a rate may rise by at most this much from the previous order (noise)


def search(pool):
    """Per book, a shortest-path pick over bumps 0..SEARCH_K-1, judged on six
    rates per order (3 bots x win, 3-swirl), measured exactly as results.txt.
    Target: a straight line from the easiest bump of the book's first order
    to min(first, median bump of the finale), per rate. The cost of a choice
    is its squared distance from the target line, plus 1000 x (each rate's
    rise over the previous order beyond TOL) and 5 x (any rise at all). So
    the rates fall steadily within each book, with small noise allowed."""
    jobs = [(n, b) for n in range(1, 47) for b in range(SEARCH_K)]
    res = pool.map(measure_cake, [order_cake(n, b) for n, b in jobs])
    table = {}
    for (n, b), m in zip(jobs, res):
        table[(n, b)] = [x[key] for x in m for key in ("win", "three")]
    bumps = []
    start = 1
    for book in BOOKS:
        orders = list(range(start, start + book["n"]))

        def ease(n, b):
            return sum(table[(n, b)])

        first = table[(orders[0], max(range(SEARCH_K), key=lambda b: ease(orders[0], b)))]
        by_ease = sorted(range(SEARCH_K), key=lambda b: ease(orders[-1], b))
        last = [min(a, z) for a, z in zip(first, table[(orders[-1], by_ease[SEARCH_K // 2])])]

        def dist(n, b, j):
            f = j / (len(orders) - 1)
            return sum((x - (a + (z - a) * f)) ** 2 for x, a, z in zip(table[(n, b)], first, last))

        def rise(n0, b0, n1, b1):
            return sum(max(0.0, x - q - TOL) + 0.005 * max(0.0, x - q)
                       for x, q in zip(table[(n1, b1)], table[(n0, b0)]))

        best = {b: (dist(orders[0], b, 0), [b]) for b in range(SEARCH_K)}  # bump -> (cost, path)
        for j, n in enumerate(orders[1:], start=1):
            nxt = {}
            for b in range(SEARCH_K):
                d = dist(n, b, j)
                nxt[b] = min((c + 1000 * rise(n - 1, pb, n, b) + d, path + [b]) for pb, (c, path) in best.items())
            best = nxt
        bumps += min(best.values())[1]
        start += book["n"]
    return bumps


# ---------------------------------------------------------------- fixtures for the Dart engine
def cake_json(seed, d, segs, swaps):
    return {"seed": seed, "dials": {k: d[k] for k in DIAL_KEYS},
            "marks": [[s[0], s[1], s[2], s[3], s[4]] for s in segs],
            "bells": swaps, "endTime": r3(segs[-1][1] + FINISH_DELAY)}


def runs_of(piped, dt):
    """Run-length recording [[t0, t1, frosting]] from a sampled list."""
    out, k = [], 0
    while k < len(piped):
        if piped[k] == 0:
            k += 1
            continue
        j = k
        while j < len(piped) and piped[j] == piped[k]:
            j += 1
        out.append([k * dt, j * dt, piped[k]])
        k = j
    return out


def export():
    out = {"format": 2}
    r = Mulberry32(12345)
    out["rng"] = {"seed": 12345, "next": [r.next() for _ in range(20)]}
    out["imul32"] = [[a, b, imul32(a, b)] for a, b in
                     ((20261204, 2654435761), (0xFFFFFFFF, 0xFFFFFFFF), (0x6D2B79F5, 61), (123456789, 987654321))]
    out["seedBump"] = SEED_BUMP
    out["orders"] = {}
    for n in range(1, 47):
        segs, swaps = order_cake(n)
        out["orders"][str(n)] = cake_json(order_seed(n), order_dials(n), segs, swaps)
    d = daily_dials()
    seed = daily_seed(2026, 12, 4)
    segs, swaps = compose(seed, d)
    out["daily"] = {"2026-12-04": dict(cake_json(seed, d, segs, swaps), ymd=20261204)}
    out["rush"] = {}
    for k in (0, 10, 25):
        seed = rush_seed(777, k)
        segs, swaps = compose(seed, rush_dials(k))
        out["rush"][str(k)] = dict(cake_json(seed, rush_dials(k), segs, swaps), runSeed=777, k=k)
    # two scored plays: a bot recording and every grade the live run must make
    out["plays"] = []
    for n, skill, bot_seed in ((10, "average (60ms)", 3), (33, "steady (35ms)", 1)):
        segs, swaps = order_cake(n)
        sg, lag, mis = SKILLS[skill]
        piped, dt = bot_pipe(segs, swaps, sg, lag, mis, bot_seed)
        p = play(segs, piped, dt)
        out["plays"].append({
            "order": n, "piped": runs_of(piped, dt),
            "events": [[e[0], e[1], e[2], e[3], e[4]] for e in p["events"]],
            "result": {k: p[k] for k in ("acc", "stars", "points", "neat", "fine", "blob", "smudge",
                                         "golden_neat", "rushes", "longest", "slump_time")}})
    with open("fixtures.json", "w", newline="\n") as f:
        json.dump(out, f, indent=1)
    print("wrote fixtures.json")


if __name__ == "__main__":
    with Pool() as pool:
        if "--export" in sys.argv:
            export()
        elif "--search" in sys.argv:
            b = search(pool)
            print("SEED_BUMP =", b)
        elif "--all" in sys.argv:
            text = results(pool)
            with open("results.txt", "w", encoding="utf-8", newline="\n") as f:
                f.write(text + "\n")
            print(text)
        else:
            cakes, rows = campaign_rows(pool)
            print(header())
            for n in range(1, 47):
                print(fmt_row(BOOKS[book_of(n)[0]]["name"], n, cakes[n - 1][0], rows[n - 1]))
