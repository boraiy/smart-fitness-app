import 'dart:math' as math;

/// Pure, testable helpers for the live-vision display path.
///
/// Nothing here talks to the network or the camera. The network still
/// delivers real measured landmarks a few times per second; these helpers
/// only (a) parse them, (b) move the *displayed* skeleton smoothly between
/// two real measurements, and (c) pick an encode size/quality tier from
/// the measured round-trip time. Interpolated points are display motion,
/// never a new measurement, and they are dropped when data goes stale.

/// One normalized landmark (x/y in 0..1 frame coordinates).
typedef PosePoint = ({double x, double y});

/// Body joints drawn by the skeleton (face/hand detail is clutter).
const Set<int> bodyLandmarkIndices = <int>{
  0,
  7,
  8,
  11,
  12,
  13,
  14,
  15,
  16,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
};

/// Canonical body connections, defined locally so the backend does not
/// have to ship them in every frame (compact=2). This is the body subset
/// of the MediaPipe pose topology the backend used to send.
const List<List<int>> bodyPoseConnections = <List<int>>[
  [11, 12], [11, 13], [13, 15], // left arm
  [12, 14], [14, 16], // right arm
  [11, 23], [12, 24], [23, 24], // torso
  [23, 25], [25, 27], [27, 29], [29, 31], [27, 31], // left leg/foot
  [24, 26], [26, 28], [28, 30], [30, 32], [28, 32], // right leg/foot
];

/// Parses landmarks from either wire format into body-only points:
///
/// * compact=2: `[[index, x, y], ...]` (a 4th visibility element is
///   tolerated and honoured when present),
/// * compact=1 / full: `[{"index": i, "x": x, "y": y,
///   "visibility": v}, ...]`.
///
/// Coordinates are normalized; a legacy pixel coordinate (> 1) is divided
/// by the frame size when that size is known. Non-body, invisible,
/// malformed and non-finite entries are dropped.
Map<int, PosePoint> parsePoseLandmarks(
  dynamic raw, {
  int frameWidth = 0,
  int frameHeight = 0,
}) {
  final points = <int, PosePoint>{};
  if (raw is! List) return points;

  void add(int? index, double? x, double? y, double visibility) {
    if (index == null || x == null || y == null) return;
    if (!bodyLandmarkIndices.contains(index)) return;
    if (visibility < 0.25 || !x.isFinite || !y.isFinite) return;
    var nx = x;
    var ny = y;
    if (nx > 1.0 && frameWidth > 0) nx = nx / frameWidth;
    if (ny > 1.0 && frameHeight > 0) ny = ny / frameHeight;
    points[index] = (x: nx, y: ny);
  }

  double? asDouble(dynamic value) => value is num ? value.toDouble() : null;

  for (final item in raw) {
    if (item is List) {
      if (item.length < 3) continue;
      add(
        asDouble(item[0])?.toInt(),
        asDouble(item[1]),
        asDouble(item[2]),
        item.length > 3 ? (asDouble(item[3]) ?? 1.0) : 1.0,
      );
    } else if (item is Map) {
      add(
        asDouble(item['index'])?.toInt(),
        asDouble(item['x']),
        asDouble(item['y']),
        asDouble(item['visibility']) ?? 1.0,
      );
    }
  }
  return points;
}

/// Smooths displayed landmarks between real network samples.
///
/// On each sample the display starts from wherever it currently is (no
/// jump), catches up to the new measurement over ~65% of the expected
/// sample interval, then extrapolates briefly along the measured
/// velocity (capped in both time and distance) while waiting for the
/// next sample. Samples older than [staleMs] are not drawn at all, and
/// a gap longer than that snaps instead of gliding across the screen.
class PoseSmoother {
  PoseSmoother({this.staleMs = 600, this.maxExtrapolateMs = 140});

  final int staleMs;
  final int maxExtrapolateMs;

  Map<int, PosePoint> _from = const {};
  Map<int, PosePoint> _target = const {};
  Map<int, PosePoint> _velocity = const {}; // normalized units / second
  int? _sampleAtMs;
  double _intervalMs = 160;

  bool get hasPose => _target.isNotEmpty;
  double get intervalMs => _intervalMs;

  void clear() {
    _from = const {};
    _target = const {};
    _velocity = const {};
    _sampleAtMs = null;
  }

  /// Feeds one real measurement taken at monotonic time [nowMs].
  /// An empty sample means "no person": the skeleton disappears at once.
  void addSample(Map<int, PosePoint> points, int nowMs) {
    if (points.isEmpty) {
      clear();
      return;
    }
    final previousAt = _sampleAtMs;
    if (previousAt == null || nowMs - previousAt > staleMs) {
      _from = points;
      _target = points;
      _velocity = const {};
      _sampleAtMs = nowMs;
      return;
    }

    final dtMs = math.max(1, nowMs - previousAt);
    // Expected gap between samples, clamped so one hiccup cannot make
    // the display crawl or race.
    _intervalMs = (_intervalMs * 0.7 + dtMs * 0.3).clamp(60.0, 350.0);

    final displayed = sampleAt(nowMs);
    final velocity = <int, PosePoint>{};
    for (final entry in points.entries) {
      final prev = _target[entry.key];
      if (prev == null) continue;
      var vx = (entry.value.x - prev.x) * 1000.0 / dtMs;
      var vy = (entry.value.y - prev.y) * 1000.0 / dtMs;
      // Cap speed so one noisy landmark cannot fling a limb.
      final speed = math.sqrt(vx * vx + vy * vy);
      const maxSpeed = 2.5; // frame-widths per second
      if (speed > maxSpeed) {
        vx *= maxSpeed / speed;
        vy *= maxSpeed / speed;
      }
      final old = _velocity[entry.key];
      velocity[entry.key] = old == null
          ? (x: vx, y: vy)
          : (x: old.x * 0.5 + vx * 0.5, y: old.y * 0.5 + vy * 0.5);
    }

    // Start from the currently displayed position: continuity, no jump
    // back to the previous measurement.
    _from = <int, PosePoint>{
      for (final entry in points.entries)
        entry.key: displayed[entry.key] ?? entry.value,
    };
    _target = points;
    _velocity = velocity;
    _sampleAtMs = nowMs;
  }

  /// Display points at monotonic time [nowMs]; empty when stale/absent.
  Map<int, PosePoint> sampleAt(int nowMs) {
    final sampleAtMs = _sampleAtMs;
    if (sampleAtMs == null || _target.isEmpty) return const {};
    final ageMs = nowMs - sampleAtMs;
    if (ageMs > staleMs) return const {};
    if (ageMs <= 0) return _from;

    final catchUpMs = (_intervalMs * 0.65).clamp(50.0, 220.0);
    final result = <int, PosePoint>{};
    if (ageMs <= catchUpMs) {
      final t = ageMs / catchUpMs;
      // Ease-out: quick to leave the old spot, gentle arriving, so the
      // hand-off into extrapolation does not visibly kink.
      final eased = 1 - (1 - t) * (1 - t);
      for (final entry in _target.entries) {
        final from = _from[entry.key] ?? entry.value;
        result[entry.key] = (
          x: from.x + (entry.value.x - from.x) * eased,
          y: from.y + (entry.value.y - from.y) * eased,
        );
      }
      return result;
    }

    final extraMs = math.min(ageMs - catchUpMs, maxExtrapolateMs.toDouble());
    for (final entry in _target.entries) {
      final velocity = _velocity[entry.key];
      if (velocity == null) {
        result[entry.key] = entry.value;
        continue;
      }
      var dx = velocity.x * extraMs / 1000.0;
      var dy = velocity.y * extraMs / 1000.0;
      // Never predict further than 5% of the frame past a measurement.
      final dist = math.sqrt(dx * dx + dy * dy);
      const maxDist = 0.05;
      if (dist > maxDist) {
        dx *= maxDist / dist;
        dy *= maxDist / dist;
      }
      result[entry.key] = (x: entry.value.x + dx, y: entry.value.y + dy);
    }
    return result;
  }

  bool isStale(int nowMs) {
    final sampleAtMs = _sampleAtMs;
    return sampleAtMs == null || nowMs - sampleAtMs > staleMs;
  }
}

/// One encode tier: frame width, JPEG quality and minimum send spacing.
class CvQualityTier {
  const CvQualityTier(this.targetWidth, this.jpegQuality, this.throttleMs);

  final int targetWidth;
  final int jpegQuality;
  final int throttleMs;

  @override
  String toString() => '${targetWidth}px/q$jpegQuality/${throttleMs}ms';
}

/// Picks an encode tier from the measured RTT (EMA) with hysteresis.
///
/// Downgrades need 2 consecutive bad samples and move one tier at a
/// time; upgrades need 10 consecutive good samples against a stricter
/// threshold, so the size does not oscillate around a boundary. The
/// smallest tier (256px/q38) still leaves MediaPipe a usable image;
/// going lower trades pose accuracy for little upload saving.
class AdaptiveCvQuality {
  static const List<CvQualityTier> tiers = <CvQualityTier>[
    CvQualityTier(360, 52, 70),
    CvQualityTier(320, 46, 85),
    CvQualityTier(288, 42, 105),
    CvQualityTier(256, 38, 130),
  ];

  /// EMA above these bounds wants the next-lower tier.
  static const List<double> _downgradeAboveMs = <double>[210, 300, 420];

  int _tierIndex = 0;
  double _emaMs = 0;
  int _badStreak = 0;
  int _goodStreak = 0;

  int get tierIndex => _tierIndex;
  CvQualityTier get tier => tiers[_tierIndex];
  double get emaMs => _emaMs;

  /// Records one measured round trip and returns the tier to use next.
  CvQualityTier recordRtt(double rttMs) {
    if (rttMs <= 0 || !rttMs.isFinite) return tier;
    _emaMs = _emaMs == 0 ? rttMs : _emaMs * 0.75 + rttMs * 0.25;

    var desired = 0;
    while (desired < _downgradeAboveMs.length &&
        _emaMs > _downgradeAboveMs[desired]) {
      desired++;
    }

    if (desired > _tierIndex) {
      _goodStreak = 0;
      if (++_badStreak >= 2) {
        _tierIndex++;
        _badStreak = 0;
      }
    } else if (desired < _tierIndex &&
        _emaMs < _downgradeAboveMs[_tierIndex - 1] - 70) {
      // Hysteresis: clearly better than the boundary, sustained.
      _badStreak = 0;
      if (++_goodStreak >= 10) {
        _tierIndex--;
        _goodStreak = 0;
      }
    } else {
      _badStreak = 0;
      _goodStreak = 0;
    }
    return tier;
  }
}

/// Exact output size for a frame of [srcWidth]x[srcHeight] rotated by
/// [rotation] degrees clockwise and capped at [targetWidth] wide.
/// Never upscales.
({int width, int height}) cvEncodedSize({
  required int srcWidth,
  required int srcHeight,
  required int rotation,
  required int targetWidth,
}) {
  final sideways = rotation == 90 || rotation == 270;
  final rotatedWidth = sideways ? srcHeight : srcWidth;
  final rotatedHeight = sideways ? srcWidth : srcHeight;
  if (rotatedWidth <= 0 || rotatedHeight <= 0) {
    return (width: 0, height: 0);
  }
  final outWidth = math.min(targetWidth, rotatedWidth);
  final outHeight = math.max(
    1,
    (outWidth * rotatedHeight / rotatedWidth).round(),
  );
  return (width: outWidth, height: outHeight);
}

/// Maps one output pixel back to the source pixel it samples, applying
/// the inverse of "rotate clockwise by [rotation], then mirror
/// horizontally if [mirror]" — the same transform the old
/// copyRotate/flip/resize chain applied, without the intermediate
/// full-frame copies.
({int x, int y}) cvSourcePixel({
  required int outX,
  required int outY,
  required int outWidth,
  required int outHeight,
  required int srcWidth,
  required int srcHeight,
  required int rotation,
  required bool mirror,
}) {
  final preMirrorX = mirror ? (outWidth - 1 - outX) : outX;
  final u = (preMirrorX + 0.5) / outWidth;
  final v = (outY + 0.5) / outHeight;

  final double su;
  final double sv;
  switch (rotation % 360) {
    case 90: // forward CW: (su, sv) -> (1 - sv, su)
      su = v;
      sv = 1 - u;
    case 180:
      su = 1 - u;
      sv = 1 - v;
    case 270: // forward CW: (su, sv) -> (sv, 1 - su)
      su = 1 - v;
      sv = u;
    default:
      su = u;
      sv = v;
  }

  return (
    x: (su * srcWidth).floor().clamp(0, srcWidth - 1),
    y: (sv * srcHeight).floor().clamp(0, srcHeight - 1),
  );
}
