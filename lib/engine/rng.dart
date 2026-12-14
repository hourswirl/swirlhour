/// mulberry32, identical to docs/prototype/pipe_sim.py `Mulberry32`.
/// Must give the same numbers on Android (64-bit ints) and the web (JS
/// doubles), so every 32-bit multiply goes through [imul32] and every add
/// is masked back to 32 bits.
class Mulberry32 {
  Mulberry32(int seed) : _a = seed & _m32;
  int _a;

  /// Float in [0, 1).
  double next() {
    _a = (_a + 0x6D2B79F5) & _m32;
    var t = _a;
    t = imul32(t ^ (t >>> 15), t | 1);
    t ^= (t + imul32(t ^ (t >>> 7), t | 61)) & _m32;
    return ((t ^ (t >>> 14)) & _m32) / 4294967296.0;
  }

  double range(double lo, double hi) => lo + (hi - lo) * next();
  bool chance(double p) => next() < p;
}

const int _m32 = 0xFFFFFFFF;

/// Low 32 bits of a*b for unsigned 32-bit a, b, exact on every platform:
/// done in 16-bit halves so no partial product reaches 2^53.
int imul32(int a, int b) {
  a &= _m32;
  b &= _m32;
  final ah = a >>> 16, al = a & 0xFFFF;
  final bh = b >>> 16, bl = b & 0xFFFF;
  return (al * bl + ((((ah * bl) + (al * bh)) & 0xFFFF) << 16)) & _m32;
}
