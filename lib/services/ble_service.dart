import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/fall_event.dart';
import '../models/sensor_sample.dart';

class BleService extends ChangeNotifier {
  static const String deviceName = 'FallDetector';
  static final Guid serviceUuid =
      Guid('6e400001-b5a3-f393-e0a9-e50e24dcca9e');
  static final Guid rxUuid = Guid('6e400002-b5a3-f393-e0a9-e50e24dcca9e');
  static final Guid txUuid = Guid('6e400003-b5a3-f393-e0a9-e50e24dcca9e');

  static const String _eventsKey = 'fall_events';
  static const String _ssidKey = 'wifi_ssid';
  static const String _lastDeviceKey = 'ble_last_device_id';
  static const String _autoConnectKey = 'ble_auto_connect';
  static const int _maxEvents = 100;
  static const int _maxSamples = 600;
  static const int _maxVitals = 60;

  SharedPreferences? _prefs;
  final List<FallEvent> _events = [];
  final List<SensorSample> _samples = [];
  List<ScanResult> _scanResults = const [];

  BluetoothDevice? _device;
  BluetoothCharacteristic? _rx;
  BluetoothCharacteristic? _tx;

  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  StreamSubscription<List<ScanResult>>? _scanResultsSub;
  StreamSubscription<bool>? _isScanningSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  StreamSubscription<List<int>>? _valueSub;

  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;
  bool _isScanning = false;
  bool _isConnecting = false;
  bool _isReady = false;
  String _status = 'Not connected';
  String? _error;
  String? _lastMessage;
  String? _lastCommand;
  DateTime? _lastSeen;
  String _wifiState = 'unknown';
  String? _ipAddress;
  String? _savedSsid;
  String? _pendingSsid;
  bool _fallActive = false;
  FallEvent? _activeEvent;
  DateTime? _lastTelemetryAt;
  double? _heartRate;
  double? _spo2;
  DateTime? _lastVitalsAt;
  final List<double> _heartRateHistory = [];
  final List<double> _spo2History = [];
  String? _lastDeviceId;
  bool _autoConnectEnabled = true;
  bool _autoConnectAttempted = false;
  Timer? _autoConnectTimer;
  Timer? _autoConnectScanTimer;
  StreamSubscription<List<ScanResult>>? _autoConnectScanSub;

  List<FallEvent> get events => List.unmodifiable(_events);
  List<SensorSample> get samples => List.unmodifiable(_samples);
  List<ScanResult> get scanResults => List.unmodifiable(_scanResults);
  BluetoothDevice? get device => _device;
  BluetoothAdapterState get adapterState => _adapterState;
  bool get isScanning => _isScanning;
  bool get isConnecting => _isConnecting;
  bool get isReady => _isReady;
  bool get isConnected => _device?.isConnected ?? false;
  bool get fallActive => _fallActive;
  String get status => _status;
  String? get error => _error;
  String? get lastMessage => _lastMessage;
  String? get lastCommand => _lastCommand;
  DateTime? get lastSeen => _lastSeen;
  String get wifiState => _wifiState;
  String? get ipAddress => _ipAddress;
  String? get savedSsid => _savedSsid;
  FallEvent? get lastEvent => _events.isEmpty ? null : _events.first;
  SensorSample? get latestSample => _samples.isEmpty ? null : _samples.last;
  DateTime? get lastTelemetryAt => _lastTelemetryAt;
  int get sampleCount => _samples.length;
  double? get heartRate => _heartRate;
  double? get spo2 => _spo2;
  DateTime? get lastVitalsAt => _lastVitalsAt;
  List<double> get heartRateHistory => List.unmodifiable(_heartRateHistory);
  List<double> get spo2History => List.unmodifiable(_spo2History);
  bool get hasVitals => _heartRate != null || _spo2 != null;
  String? get lastDeviceId => _lastDeviceId;
  bool get autoConnectEnabled => _autoConnectEnabled;

  bool get isTelemetryLive {
    final last = _lastTelemetryAt;
    if (last == null || !isReady) return false;
    return DateTime.now().difference(last) < const Duration(seconds: 3);
  }

  bool get isVitalsLive {
    final last = _lastVitalsAt;
    if (last == null || !isReady) return false;
    return DateTime.now().difference(last) < const Duration(seconds: 5);
  }

  String get deviceLabel {
    final name = _device?.platformName ?? '';
    if (name.isNotEmpty) return name;
    final advName = _device?.advName ?? '';
    if (advName.isNotEmpty) return advName;
    return deviceName;
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _savedSsid = _prefs?.getString(_ssidKey);
    _lastDeviceId = _prefs?.getString(_lastDeviceKey);
    _autoConnectEnabled = _prefs?.getBool(_autoConnectKey) ?? true;
    _loadEvents();

    try {
      _adapterState = FlutterBluePlus.adapterStateNow;
    } catch (_) {
      _adapterState = BluetoothAdapterState.unknown;
    }

    _adapterSub = FlutterBluePlus.adapterState.listen((state) {
      _adapterState = state;
      if (state == BluetoothAdapterState.off) {
        _status = 'Bluetooth is off';
      } else if (state == BluetoothAdapterState.on) {
        _scheduleAutoConnect(const Duration(milliseconds: 800));
      }
      notifyListeners();
    });

    _scanResultsSub = FlutterBluePlus.scanResults.listen((results) {
      _scanResults = results;
      notifyListeners();
    });

    _isScanningSub = FlutterBluePlus.isScanning.listen((value) {
      _isScanning = value;
      notifyListeners();
    });

    if (_adapterState == BluetoothAdapterState.on) {
      _scheduleAutoConnect(const Duration(milliseconds: 900));
    }
  }

  void _loadEvents() {
    final raw = _prefs?.getString(_eventsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          _events.add(FallEvent.fromJson(item));
        }
      }
    } catch (_) {
      _events.clear();
    }
  }

  Future<void> _persistEvents() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final raw = jsonEncode(_events.map((event) => event.toJson()).toList());
    await prefs.setString(_eventsKey, raw);
  }

  Future<String?> startScan() async {
    _error = null;
    if (_adapterState == BluetoothAdapterState.off) {
      _error = 'Bluetooth is off. Please turn on Bluetooth.';
      notifyListeners();
      return _error;
    }

    final permissionError = await _ensurePermissions();
    if (permissionError != null) {
      _error = permissionError;
      notifyListeners();
      return permissionError;
    }

    try {
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
      _scanResults = const [];
      notifyListeners();
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 12),
        androidScanMode: AndroidScanMode.lowLatency,
        androidCheckLocationServices: false,
      );
      _isScanning = true;
      notifyListeners();
      return null;
    } catch (error) {
      _error = _friendlyError(error);
      notifyListeners();
      return _error;
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    _isScanning = false;
    notifyListeners();
  }

  Future<String?> connect(BluetoothDevice target, {bool auto = false}) async {
    _cancelAutoConnect();
    final permissionError = await _ensurePermissions();
    if (permissionError != null) {
      _error = permissionError;
      notifyListeners();
      return permissionError;
    }

    await stopScan();
    if (!auto) {
      _autoConnectAttempted = true;
    }
    _isConnecting = true;
    _error = null;
    _status = auto ? 'Reconnecting...' : 'Connecting...';
    _device = target;
    _samples.clear();
    _lastTelemetryAt = null;
    _heartRate = null;
    _spo2 = null;
    _lastVitalsAt = null;
    _heartRateHistory.clear();
    _spo2History.clear();
    notifyListeners();

    try {
      if (target.isConnected) {
        await target.disconnect();
      }

      await target.connect(
        license: License.nonprofit,
        timeout: Duration(seconds: auto ? 8 : 20),
        mtu: 185,
      );

      _connectionSub = target.connectionState.listen(_onConnectionState);

      final services = await target.discoverServices();
      BluetoothService? service;
      for (final item in services) {
        if (item.uuid == serviceUuid) {
          service = item;
          break;
        }
      }
      if (service == null) {
        throw StateError('BLE service not found on device');
      }

      for (final characteristic in service.characteristics) {
        if (characteristic.uuid == rxUuid) {
          _rx = characteristic;
        } else if (characteristic.uuid == txUuid) {
          _tx = characteristic;
        }
      }
      if (_rx == null || _tx == null) {
        throw StateError('BLE data channel not found');
      }

      await _tx!.setNotifyValue(true);
      await _valueSub?.cancel();
      _valueSub = _tx!.onValueReceived.listen(_handleData);

      try {
        final initial = await _tx!.read();
        if (initial.isNotEmpty) {
          _handleData(initial);
        }
      } catch (_) {}

      _isReady = true;
      _status = 'Connected';
      _lastSeen = DateTime.now();
      _error = null;
      _lastDeviceId = target.remoteId.str;
      final prefs = _prefs;
      if (prefs != null) {
        try {
          await prefs.setString(_lastDeviceKey, _lastDeviceId!);
        } catch (_) {}
      }
      return null;
    } catch (error) {
      _error = _friendlyError(error);
      _status = 'Connection failed';
      await _detach(disconnect: true);
      return _error;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    _autoConnectAttempted = true;
    _cancelAutoConnect();
    await _detach(disconnect: true);
    _device = null;
    _status = 'Not connected';
    notifyListeners();
  }

  Future<void> _detach({bool disconnect = false}) async {
    final target = _device;
    await _valueSub?.cancel();
    _valueSub = null;
    await _connectionSub?.cancel();
    _connectionSub = null;
    _rx = null;
    _tx = null;
    _isReady = false;
    _lastSeen = null;

    if (disconnect && target != null && target.isConnected) {
      try {
        await target.disconnect();
      } catch (_) {}
    }
  }

  void _onConnectionState(BluetoothConnectionState state) {
    if (state == BluetoothConnectionState.disconnected) {
      final wasReady = _isReady;
      _isReady = false;
      _rx = null;
      _tx = null;
      _lastSeen = null;
      _status = 'Disconnected';
      _connectionSub?.cancel();
      _connectionSub = null;
      _valueSub?.cancel();
      _valueSub = null;
      if (wasReady && _autoConnectEnabled && _lastDeviceId != null) {
        _autoConnectAttempted = false;
        _scheduleAutoConnect(const Duration(seconds: 2));
      }
      notifyListeners();
    }
  }

  void _handleData(List<int> data) {
    final text = utf8.decode(data, allowMalformed: true).trim();
    if (text.isEmpty) return;

    _lastMessage = text;
    _lastSeen = DateTime.now();

    for (final line in text.split(RegExp(r'[\r\n]+'))) {
      final message = line.trim();
      if (message.isNotEmpty) {
        _handleMessage(message);
      }
    }
    notifyListeners();
  }

  void _handleMessage(String message) {
    if (message == 'READY') {
      _isReady = true;
      _status = 'Device ready';
      return;
    }

    if (message == 'FALL') {
      _startFallEvent();
      return;
    }

    if (message == 'CLEAR') {
      _fallActive = false;
      _activeEvent = null;
      return;
    }

    if (message.startsWith('TEL:')) {
      _handleTelemetry(message.substring(4));
      return;
    }

    if (message.startsWith('I:')) {
      _updateActiveEvent(impact: _parseNumber(message.substring(2)));
      return;
    }

    if (message.startsWith('T:')) {
      final tilt = _parseNumber(message.substring(2));
      _updateActiveEvent(tilt: tilt == null ? null : tilt.round());
      return;
    }

    if (message.startsWith('HR:')) {
      _updateHeartRate(_parseNumber(message.substring(3)));
      return;
    }

    if (message.startsWith('SPO2:')) {
      _updateSpo2(_parseNumber(message.substring(5)));
      return;
    }

    if (message == 'WIFI:UP') {
      _wifiState = 'connected';
      return;
    }

    if (message.startsWith('IP:')) {
      _ipAddress = message.substring(3).trim();
      _wifiState = 'connected';
      return;
    }

    if (message == 'WIFI:DOWN') {
      _wifiState = 'disconnected';
      _ipAddress = null;
      return;
    }

    if (message == 'WIFI:FAIL') {
      _wifiState = 'failed';
      return;
    }

    if (message == 'CFG:OK') {
      _wifiState = 'configuring';
      if (_pendingSsid != null) {
        _savedSsid = _pendingSsid;
        _prefs?.setString(_ssidKey, _pendingSsid!);
        _pendingSsid = null;
      }
      return;
    }

    if (message == 'CFG:ERR') {
      _wifiState = 'error';
      _pendingSsid = null;
      return;
    }

    if (message == 'CFG:BUSY') {
      _wifiState = 'busy';
      return;
    }

    if (message == 'CFG:CLR') {
      _wifiState = 'cleared';
      _ipAddress = null;
      _savedSsid = null;
      _pendingSsid = null;
      _prefs?.remove(_ssidKey);
    }
  }

  void _handleTelemetry(String payload) {
    final parts = payload.split(',');
    if (parts.length < 9) return;

    final values = <double>[];
    for (final part in parts.take(9)) {
      final value = double.tryParse(part.trim());
      if (value == null) return;
      values.add(value);
    }

    final now = DateTime.now();
    _samples.add(
      SensorSample(
        time: now,
        ax: values[0],
        ay: values[1],
        az: values[2],
        gx: values[3],
        gy: values[4],
        gz: values[5],
        pitch: values[6],
        roll: values[7],
        temperature: values[8],
        heartRate: _heartRate,
        spo2: _spo2,
      ),
    );
    if (_samples.length > _maxSamples) {
      _samples.removeRange(0, _samples.length - _maxSamples);
    }
    _lastTelemetryAt = now;
  }

  void _updateHeartRate(double? value) {
    if (value == null || value < 30 || value > 220) return;
    _heartRate = value;
    _lastVitalsAt = DateTime.now();
    _heartRateHistory.add(value);
    if (_heartRateHistory.length > _maxVitals) {
      _heartRateHistory.removeRange(0, _heartRateHistory.length - _maxVitals);
    }
  }

  void _updateSpo2(double? value) {
    if (value == null || value < 50 || value > 100) return;
    _spo2 = value;
    _lastVitalsAt = DateTime.now();
    _spo2History.add(value);
    if (_spo2History.length > _maxVitals) {
      _spo2History.removeRange(0, _spo2History.length - _maxVitals);
    }
  }

  void _startFallEvent() {
    final now = DateTime.now();
    final event = FallEvent(
      id: now.microsecondsSinceEpoch.toString(),
      time: now,
    );
    _events.insert(0, event);
    if (_events.length > _maxEvents) {
      _events.removeRange(_maxEvents, _events.length);
    }
    _activeEvent = event;
    _fallActive = true;
    _persistEvents();
  }

  void _updateActiveEvent({double? impact, int? tilt}) {
    final event = _activeEvent;
    if (event == null) return;
    if (impact != null) event.impactG = impact;
    if (tilt != null) event.tiltDeg = tilt;
    _persistEvents();
  }

  double? _parseNumber(String value) {
    final cleaned = value.replaceAll(RegExp(r'[^0-9+\-.]'), '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  Future<String?> provisionWifi(String ssid, String password) async {
    final trimmedSsid = ssid.trim();
    if (trimmedSsid.isEmpty) return 'Enter a WiFi name';
    if (trimmedSsid.contains(',')) return 'WiFi name cannot contain a comma';
    if (trimmedSsid.length > 32) return 'WiFi name must be 32 characters or fewer';
    if (password.length > 64) {
      return 'WiFi password must be 64 characters or fewer';
    }

    final error = await _writeCommand('WIFI:$trimmedSsid,$password');
    if (error != null) return error;

    _pendingSsid = trimmedSsid;
    _wifiState = 'sending';
    _ipAddress = null;
    notifyListeners();
    return null;
  }

  Future<String?> clearWifi() async {
    final error = await _writeCommand('WIFI:CLR');
    if (error != null) return error;
    _wifiState = 'sending';
    notifyListeners();
    return null;
  }

  Future<String?> clearDeviceFall() async {
    final error = await _writeCommand('CLR');
    if (error != null) return error;
    _fallActive = false;
    _activeEvent = null;
    notifyListeners();
    return null;
  }

  Future<String?> _writeCommand(String command) async {
    final rx = _rx;
    if (!_isReady || rx == null) {
      return 'Device is not connected';
    }
    try {
      await rx.write(
        utf8.encode(command),
        withoutResponse: false,
        allowLongWrite: true,
      );
      _lastCommand = command;
      notifyListeners();
      return null;
    } catch (error) {
      _error = _friendlyError(error);
      notifyListeners();
      return _error;
    }
  }

  Future<void> clearHistory() async {
    _events.clear();
    _activeEvent = null;
    _fallActive = false;
    await _persistEvents();
    notifyListeners();
  }

  Future<void> setAutoConnectEnabled(bool enabled) async {
    if (_autoConnectEnabled == enabled) return;
    _autoConnectEnabled = enabled;
    final prefs = _prefs;
    if (prefs != null) {
      try {
        await prefs.setBool(_autoConnectKey, enabled);
      } catch (_) {}
    }

    final wasAutoScanning = _autoConnectScanSub != null;
    _cancelAutoConnect();
    if (!enabled) {
      _autoConnectAttempted = true;
      if (wasAutoScanning) {
        await stopScan();
      }
    } else {
      _autoConnectAttempted = false;
      _scheduleAutoConnect(const Duration(milliseconds: 300));
    }
    notifyListeners();
  }

  void _scheduleAutoConnect(Duration delay) {
    if (!_autoConnectEnabled || _lastDeviceId == null) return;
    if (isConnected || _isConnecting || _isScanning) return;
    _autoConnectTimer?.cancel();
    _autoConnectTimer = Timer(delay, () {
      _autoConnectTimer = null;
      unawaited(_tryAutoConnect());
    });
  }

  void _cancelAutoConnect() {
    _autoConnectTimer?.cancel();
    _autoConnectTimer = null;
    _autoConnectScanTimer?.cancel();
    _autoConnectScanTimer = null;
    final sub = _autoConnectScanSub;
    _autoConnectScanSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  Future<void> _tryAutoConnect() async {
    final id = _lastDeviceId;
    if (!_autoConnectEnabled || id == null) return;
    if (isConnected || _isConnecting || _isScanning) return;
    if (_autoConnectAttempted) return;
    if (_adapterState != BluetoothAdapterState.on) return;
    if (!await _hasBlePermissions()) return;

    _autoConnectAttempted = true;
    _status = 'Reconnecting to saved device...';
    _error = null;
    notifyListeners();

    BluetoothDevice target;
    try {
      target = BluetoothDevice.fromId(id);
    } catch (_) {
      await _autoConnectByScan(id);
      return;
    }

    final error = await connect(target, auto: true);
    if (error == null) return;
    await _autoConnectByScan(id);
  }

  Future<void> _autoConnectByScan(String id) async {
    if (isConnected || _isConnecting) return;
    _status = 'Searching for saved device...';
    _error = null;
    notifyListeners();

    final scanError = await startScan();
    if (scanError != null) {
      _status = 'Not connected';
      _error = null;
      notifyListeners();
      return;
    }

    _autoConnectScanSub = FlutterBluePlus.scanResults.listen((results) {
      if (_autoConnectScanSub == null) return;
      if (isConnected || _isConnecting) return;
      for (final result in results) {
        if (result.device.remoteId.str == id) {
          unawaited(_handleAutoConnectMatch(result.device));
          return;
        }
      }
    });

    _autoConnectScanTimer?.cancel();
    _autoConnectScanTimer = Timer(const Duration(seconds: 13), () {
      _autoConnectScanTimer = null;
      _cancelAutoConnect();
      unawaited(stopScan());
      if (!isConnected && !_isConnecting) {
        _status = 'Saved device not found';
        _error = null;
        notifyListeners();
      }
    });
  }

  Future<void> _handleAutoConnectMatch(BluetoothDevice device) async {
    if (isConnected || _isConnecting) return;
    _autoConnectScanTimer?.cancel();
    _autoConnectScanTimer = null;
    final sub = _autoConnectScanSub;
    _autoConnectScanSub = null;
    await sub?.cancel();
    await stopScan();
    if (isConnected || _isConnecting) return;
    final error = await connect(device, auto: true);
    if (error != null) {
      _status = 'Saved device not found';
      _error = null;
      notifyListeners();
    }
  }

  Future<bool> _hasBlePermissions() async {
    if (kIsWeb) return true;
    try {
      if (Platform.isAndroid) {
        final scan = await Permission.bluetoothScan.status;
        final connect = await Permission.bluetoothConnect.status;
        if (!scan.isGranted || !connect.isGranted) return false;
        final sdk = _androidSdkVersion();
        if (sdk != null && sdk <= 30) {
          final location = await Permission.locationWhenInUse.status;
          if (!location.isGranted) return false;
        }
        return true;
      }
      if (Platform.isIOS) {
        return (await Permission.bluetooth.status).isGranted;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _ensurePermissions() async {
    if (kIsWeb) return null;

    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();

      final denied = statuses.values.any((status) => !status.isGranted);
      if (denied) {
        final permanentlyDenied = statuses.values.any(
          (status) => status.isPermanentlyDenied,
        );
        if (permanentlyDenied) {
          await openAppSettings();
          return 'Grant Bluetooth permission in the app settings';
        }
        return 'Bluetooth permission is required to scan and connect';
      }

      final sdk = _androidSdkVersion();
      if (sdk != null && sdk <= 30) {
        final location = await Permission.locationWhenInUse.request();
        if (!location.isGranted) {
          return 'Location permission is required to scan BLE on older Android versions';
        }
      }
    } else if (Platform.isIOS) {
      final status = await Permission.bluetooth.request();
      if (!status.isGranted) {
        return 'Bluetooth permission is required to connect';
      }
    }

    return null;
  }

  int? _androidSdkVersion() {
    if (!Platform.isAndroid) return null;
    final match =
        RegExp(r'API (\d+)').firstMatch(Platform.operatingSystemVersion);
    if (match == null) return null;
    return int.tryParse(match.group(1) ?? '');
  }

  String _friendlyError(Object error) {
    final text = error.toString();
    final lower = text.toLowerCase();
    if (lower.contains('timeout')) return 'Connection timed out';
    if (lower.contains('permission')) return 'Bluetooth permission missing';
    if (lower.contains('bluetooth is off')) return 'Bluetooth is off';
    if (text.contains('BLE service not found') ||
        text.contains('BLE data channel not found')) {
      return text.replaceFirst('Bad state: ', '');
    }
    if (lower.contains('not found')) return 'Device not found';
    return text;
  }

  @override
  void dispose() {
    _autoConnectTimer?.cancel();
    _autoConnectScanTimer?.cancel();
    _autoConnectScanSub?.cancel();
    _adapterSub?.cancel();
    _scanResultsSub?.cancel();
    _isScanningSub?.cancel();
    _connectionSub?.cancel();
    _valueSub?.cancel();
    super.dispose();
  }
}
