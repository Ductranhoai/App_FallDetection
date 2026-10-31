import 'package:intl/intl.dart';

String formatDateTime(DateTime? value) {
  if (value == null) return '--';
  return DateFormat('dd/MM/yyyy HH:mm:ss').format(value);
}

String formatTime(DateTime? value) {
  if (value == null) return '--';
  return DateFormat('HH:mm:ss').format(value);
}

String formatImpact(double? value) {
  if (value == null) return '--';
  return '${value.toStringAsFixed(2)} g';
}

String formatTilt(int? value) {
  if (value == null) return '--';
  return '$value°';
}

String formatDecimal(double? value, {int digits = 1}) {
  if (value == null) return '--';
  return value.toStringAsFixed(digits);
}

String formatRelativeTime(DateTime? value) {
  if (value == null) return 'No data yet';
  final diff = DateTime.now().difference(value);
  if (diff.inSeconds < 5) return 'Just now';
  if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

String formatDateHeader(DateTime value) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(value.year, value.month, value.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  return DateFormat('dd MMM yyyy').format(value);
}

String formatClock(DateTime? value) {
  if (value == null) return '--:--';
  return DateFormat('HH:mm').format(value);
}

String formatShortDateTime(DateTime? value) {
  if (value == null) return '--';
  return DateFormat('dd MMM, HH:mm').format(value);
}

String wifiStateLabel(String state) {
  switch (state) {
    case 'sending':
      return 'Sending configuration';
    case 'configuring':
      return 'Connecting to WiFi';
    case 'connected':
      return 'WiFi connected';
    case 'disconnected':
      return 'WiFi disconnected';
    case 'failed':
      return 'WiFi connection failed';
    case 'error':
      return 'Invalid WiFi configuration';
    case 'busy':
      return 'Device is busy';
    case 'cleared':
      return 'WiFi removed';
    default:
      return 'No WiFi information';
  }
}
