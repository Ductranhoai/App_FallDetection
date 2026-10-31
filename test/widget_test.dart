import 'package:flutter_test/flutter_test.dart';

import 'package:fall_detection_app/models/fall_event.dart';
import 'package:fall_detection_app/utils/formatters.dart';

void main() {
  test('formats fall event values', () {
    expect(formatImpact(3.456), '3.46 g');
    expect(formatImpact(null), '--');
    expect(formatTilt(42), '42°');
    expect(formatTilt(null), '--');
    expect(wifiStateLabel('connected'), 'WiFi connected');
  });

  test('round-trips a fall event', () {
    final event = FallEvent(
      id: '1',
      time: DateTime(2026, 10, 31, 12, 30),
      impactG: 4.2,
      tiltDeg: 75,
    );
    final restored = FallEvent.fromJson(event.toJson());
    expect(restored.id, event.id);
    expect(restored.time, event.time);
    expect(restored.impactG, event.impactG);
    expect(restored.tiltDeg, event.tiltDeg);
  });
}
