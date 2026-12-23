import 'package:flutter_test/flutter_test.dart';

import 'package:fit_pro/services/live_vision.dart';

void main() {
  group('parsePoseLandmarks', () {
    test('parses compact=2 body-only arrays', () {
      final points = parsePoseLandmarks([
        [11, 0.40, 0.30],
        [12, 0.60, 0.30],
        [23, 0.45, 0.60],
      ]);
      expect(points.keys, containsAll(<int>[11, 12, 23]));
      expect(points[11]!.x, closeTo(0.40, 1e-9));
      expect(points[23]!.y, closeTo(0.60, 1e-9));
    });

    test('still parses compact=1 maps with visibility', () {
      final points = parsePoseLandmarks([
        {'index': 11, 'x': 0.4, 'y': 0.3, 'visibility': 0.9},
        {'index': 15, 'x': 0.2, 'y': 0.5, 'visibility': 0.1}, // invisible
        {'index': 1, 'x': 0.5, 'y': 0.2, 'visibility': 1.0}, // face: dropped
      ]);
      expect(points.keys, <int>[11]);
    });

    test('drops malformed input and normalizes legacy pixels', () {
      expect(parsePoseLandmarks(null), isEmpty);
      expect(parsePoseLandmarks('nope'), isEmpty);
      expect(
        parsePoseLandmarks([
          [11, 0.4],
          ['x', 0.4, 0.3],
        ]),
        isEmpty,
      );
      final points = parsePoseLandmarks(
        [
          {'index': 11, 'x': 180, 'y': 320, 'visibility': 1},
        ],
        frameWidth: 360,
        frameHeight: 640,
      );
      expect(points[11]!.x, closeTo(0.5, 1e-9));
      expect(points[11]!.y, closeTo(0.5, 1e-9));
    });

    test('local connections only join body landmarks', () {
      for (final pair in bodyPoseConnections) {
        expect(bodyLandmarkIndices, contains(pair[0]));
        expect(bodyLandmarkIndices, contains(pair[1]));
      }
      expect(bodyPoseConnections, contains(equals(<int>[11, 12])));
      expect(bodyPoseConnections, contains(equals(<int>[23, 25])));
    });
  });

  group('PoseSmoother', () {
    Map<int, PosePoint> at(double x) => {11: (x: x, y: 0.5)};

    test('interpolates between real samples without jumping', () {
      final smoother = PoseSmoother();
      smoother.addSample(at(0.0), 0);
      smoother.addSample(at(0.2), 200);
      // At the moment the new sample lands, display is still near the
      // previous position, then moves toward the measurement.
      expect(smoother.sampleAt(200)[11]!.x, closeTo(0.0, 0.01));
      final mid = smoother.sampleAt(265)[11]!.x; // halfway through catch-up
      expect(mid, greaterThan(0.05));
      expect(mid, lessThan(0.2));
      expect(smoother.sampleAt(400)[11]!.x, greaterThanOrEqualTo(0.2));
    });

    test('extrapolation is capped in distance', () {
      final smoother = PoseSmoother();
      smoother.addSample(at(0.0), 0);
      smoother.addSample(at(0.4), 100); // very fast motion
      final predicted = smoother.sampleAt(450)[11]!.x;
      expect(predicted, greaterThan(0.4));
      expect(predicted, lessThanOrEqualTo(0.45 + 1e-9));
    });

    test('stale pose disappears and a later sample snaps', () {
      final smoother = PoseSmoother();
      smoother.addSample(at(0.1), 0);
      expect(smoother.sampleAt(600), isNotEmpty);
      expect(smoother.sampleAt(601), isEmpty);
      expect(smoother.isStale(601), isTrue);
      smoother.addSample(at(0.9), 2000);
      expect(smoother.sampleAt(2000)[11]!.x, closeTo(0.9, 1e-9));
    });

    test('empty sample (person lost) clears immediately', () {
      final smoother = PoseSmoother();
      smoother.addSample(at(0.5), 0);
      smoother.addSample(const {}, 50);
      expect(smoother.hasPose, isFalse);
      expect(smoother.sampleAt(50), isEmpty);
    });
  });

  group('AdaptiveCvQuality', () {
    test('good RTT stays at 360/q52', () {
      final quality = AdaptiveCvQuality();
      for (var i = 0; i < 20; i++) {
        quality.recordRtt(150);
      }
      expect(quality.tier.targetWidth, 360);
      expect(quality.tier.jpegQuality, 52);
    });

    test('sustained slow RTT steps down one tier at a time', () {
      final quality = AdaptiveCvQuality();
      quality.recordRtt(500);
      expect(quality.tierIndex, 0, reason: 'one bad sample must not drop');
      for (var i = 0; i < 30; i++) {
        quality.recordRtt(500);
      }
      expect(quality.tier.targetWidth, 256);
      expect(quality.tier.jpegQuality, 38);
      expect(quality.tier.throttleMs, 130);
    });

    test('hysteresis: borderline RTT does not oscillate tiers', () {
      final quality = AdaptiveCvQuality();
      for (var i = 0; i < 10; i++) {
        quality.recordRtt(260); // settle into tier 1 (320px)
      }
      expect(quality.tierIndex, 1);
      // Hovering just under the 210ms boundary must not bounce back up:
      // upgrade needs EMA < 140 sustained.
      for (var i = 0; i < 30; i++) {
        quality.recordRtt(i.isEven ? 190 : 230);
      }
      expect(quality.tierIndex, 1);
    });

    test('sustained recovery upgrades back, gradually', () {
      final quality = AdaptiveCvQuality();
      for (var i = 0; i < 30; i++) {
        quality.recordRtt(500);
      }
      expect(quality.tierIndex, 3);
      for (var i = 0; i < 200; i++) {
        quality.recordRtt(100);
      }
      expect(quality.tierIndex, 0);
    });
  });

  group('encoder geometry', () {
    test('encoded size caps width after rotation, never upscales', () {
      // 720x1280 sensor, rotated 90 -> 1280 wide upright, cap 360.
      var size = cvEncodedSize(
        srcWidth: 1280,
        srcHeight: 720,
        rotation: 90,
        targetWidth: 360,
      );
      expect(size.width, 360);
      expect(size.height, 640);
      // Already small: untouched.
      size = cvEncodedSize(
        srcWidth: 320,
        srcHeight: 240,
        rotation: 0,
        targetWidth: 360,
      );
      expect(size, (width: 320, height: 240));
      // Lowest tier keeps aspect.
      size = cvEncodedSize(
        srcWidth: 1280,
        srcHeight: 720,
        rotation: 270,
        targetWidth: 256,
      );
      expect(size.width, 256);
      expect(size.height, (256 * 1280 / 720).round());
    });

    test('source mapping matches rotate-then-mirror corners', () {
      // Identity.
      var p = cvSourcePixel(
        outX: 0,
        outY: 0,
        outWidth: 100,
        outHeight: 100,
        srcWidth: 100,
        srcHeight: 100,
        rotation: 0,
        mirror: false,
      );
      expect(p, (x: 0, y: 0));
      // Mirror only: output top-left samples source top-right.
      p = cvSourcePixel(
        outX: 0,
        outY: 0,
        outWidth: 100,
        outHeight: 100,
        srcWidth: 100,
        srcHeight: 100,
        rotation: 0,
        mirror: true,
      );
      expect(p, (x: 99, y: 0));
      // Rotate 90 CW: output top-right is source top-left.
      p = cvSourcePixel(
        outX: 99,
        outY: 0,
        outWidth: 100,
        outHeight: 100,
        srcWidth: 100,
        srcHeight: 100,
        rotation: 90,
        mirror: false,
      );
      expect(p, (x: 0, y: 0));
      // Rotate 270 CW: output bottom-left is source top-left.
      p = cvSourcePixel(
        outX: 0,
        outY: 99,
        outWidth: 100,
        outHeight: 100,
        srcWidth: 100,
        srcHeight: 100,
        rotation: 270,
        mirror: false,
      );
      expect(p, (x: 0, y: 0));
      // Front camera (270 + mirror) matches the old chain
      // flipHorizontal(copyRotate(src, 270)): out(0,0) = src(99,99).
      p = cvSourcePixel(
        outX: 0,
        outY: 0,
        outWidth: 100,
        outHeight: 100,
        srcWidth: 100,
        srcHeight: 100,
        rotation: 270,
        mirror: true,
      );
      expect(p, (x: 99, y: 99));
    });
  });
}
