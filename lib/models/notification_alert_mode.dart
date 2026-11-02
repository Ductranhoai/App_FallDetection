enum NotificationAlertMode { sound, silent }

extension NotificationAlertModeInfo on NotificationAlertMode {
  String get label {
    return switch (this) {
      NotificationAlertMode.sound => 'Sound & vibration',
      NotificationAlertMode.silent => 'Silent · vibrate only',
    };
  }

  String get description {
    return switch (this) {
      NotificationAlertMode.sound => 'Play the alert sound and vibrate.',
      NotificationAlertMode.silent => 'Keep notifications muted and vibrate only.',
    };
  }
}
