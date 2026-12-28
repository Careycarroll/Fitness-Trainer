/// Deterministic Mulberry32 PRNG matching `SeededRng` in `PlannerEngine.kt`.
class SeededRng {
  SeededRng(int seed) : _state = seed & 0xFFFFFFFF;

  int _state;

  /// JS-safe 32-bit unsigned multiplication so Web and native produce identical results.
  static int _imul32(int a, int b) {
    final ah = (a >>> 16) & 0xFFFF;
    final al = a & 0xFFFF;
    final bh = (b >>> 16) & 0xFFFF;
    final bl = b & 0xFFFF;
    return ((al * bl) + (((ah * bl + al * bh) << 16) & 0xFFFFFFFF)) & 0xFFFFFFFF;
  }

  double next() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = _state;
    t = _imul32(t ^ (t >>> 15), t | 1);
    t = (t ^ ((t + _imul32(t ^ (t >>> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    final out = (t ^ (t >>> 14)) & 0xFFFFFFFF;
    return out / 4294967296.0;
  }

  T? pick<T>(List<T> items) {
    if (items.isEmpty) return null;
    final idx = (next() * items.length).floor().clamp(0, items.length - 1);
    return items[idx];
  }
}
