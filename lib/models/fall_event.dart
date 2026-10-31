class FallEvent {
  FallEvent({
    required this.id,
    required this.time,
    this.impactG,
    this.tiltDeg,
  });

  final String id;
  final DateTime time;
  double? impactG;
  int? tiltDeg;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'time': time.toIso8601String(),
      'impactG': impactG,
      'tiltDeg': tiltDeg,
    };
  }

  factory FallEvent.fromJson(Map<String, dynamic> json) {
    return FallEvent(
      id: json['id'] as String? ?? '',
      time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
      impactG: (json['impactG'] as num?)?.toDouble(),
      tiltDeg: (json['tiltDeg'] as num?)?.toInt(),
    );
  }
}
