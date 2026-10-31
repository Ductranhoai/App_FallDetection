import 'package:flutter_test/flutter_test.dart';

import 'package:fall_detection_app/models/sensor_sample.dart';
import 'package:fall_detection_app/utils/formatters.dart';

void main() {
  test('derives magnitude, rotation and tilt from a sample', () {
    final sample = SensorSample(
      time: DateTime(2026, 10, 31, 12, 0),
      ax: 3,
      ay: 4,
      az: 0,
      gx: 0,
      gy: 0,
      gz: 5,
      pitch: -30,
      roll: 60,
      temperature: 31.5,
    );

    expect(sample.magnitude, closeTo(5, 0.0001));
    expect(sample.rotationMagnitude, closeTo(5, 0.0001));
    expect(sample.maxTilt, 60);
  });

  test('formats new dashboard values', () {
    expect(formatDecimal(12.34), '12.3');
    expect(formatDecimal(null), '--');
    expect(formatClock(null), '--:--');
    expect(formatRelativeTime(null), 'No data yet');
  });
}
