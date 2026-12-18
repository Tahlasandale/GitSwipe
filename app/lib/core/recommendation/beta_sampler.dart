import 'dart:math' as math;

/// Pure-Dart Beta(alpha, beta) sampler using Marsaglia & Tsang's Gamma method.
abstract final class BetaSampler {
  static double sample(double alpha, double beta, math.Random rng) {
    final a = alpha <= 0 ? 1.0 : alpha;
    final b = beta <= 0 ? 1.0 : beta;
    final x = _sampleGamma(a, rng);
    final y = _sampleGamma(b, rng);
    final sum = x + y;
    if (sum <= 0) return a / (a + b);
    return (x / sum).clamp(0.0, 1.0);
  }

  static double _sampleGamma(double shape, math.Random rng) {
    if (shape < 1.0) {
      final u = math.max(1e-12, rng.nextDouble());
      return _sampleGamma(shape + 1.0, rng) * math.pow(u, 1.0 / shape);
    }

    final d = shape - 1.0 / 3.0;
    final c = 1.0 / math.sqrt(9.0 * d);

    while (true) {
      final x = _sampleStandardNormal(rng);
      final vBase = 1.0 + c * x;
      if (vBase <= 0) continue;
      final v = vBase * vBase * vBase;
      final u = math.max(1e-12, rng.nextDouble());
      final x2 = x * x;
      if (u < 1.0 - 0.0331 * x2 * x2) {
        return d * v;
      }
      if (math.log(u) < 0.5 * x2 + d * (1.0 - v + math.log(v))) {
        return d * v;
      }
    }
  }

  static double _sampleStandardNormal(math.Random rng) {
    final u1 = math.max(1e-12, rng.nextDouble());
    final u2 = rng.nextDouble();
    return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);
  }
}
