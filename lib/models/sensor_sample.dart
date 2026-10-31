import 'dart:math' as math;

class SensorSample {
  const SensorSample({
    required this.time,
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
    required this.pitch,
    required this.roll,
    required this.temperature,
  });

  final DateTime time;
  final double ax;
  final double ay;
  final double az;
  final double gx;
  final double gy;
  final double gz;
  final double pitch;
  final double roll;
  final double temperature;

  double get magnitude => math.sqrt(ax * ax + ay * ay + az * az);

  double get rotationMagnitude =>
      math.sqrt(gx * gx + gy * gy + gz * gz);

  double get maxTilt => math.max(pitch.abs(), roll.abs());
}
