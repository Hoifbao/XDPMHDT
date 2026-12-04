import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  BEACON CONFIG – chỉnh khi test thực tế
// ─────────────────────────────────────────────────────────────────────────────

class BeaconConfig {
  BeaconConfig._();

  /// Ngưỡng RSSI để coi là vào vùng (dBm). Chỉnh lớn hơn nếu phạm vi quá xa.
  static const int rssiEnter = -75;

  /// Ngưỡng RSSI để coi là rời vùng (dBm). Phải nhỏ hơn rssiEnter để tránh
  /// nhảy qua lại (hysteresis).
  static const int rssiExit = -85;

  /// Không thấy beacon quá thời gian này → coi là đã rời vùng.
  static const Duration exitTimeout = Duration(seconds: 10);

  /// Beacon khác chỉ thay beacon hiện tại khi RSSI trung bình mạnh hơn ít nhất ngần này (dBm).
  static const int switchMarginDbm = 5;

  /// Số lần đọc liên tiếp beacon mới phải đạt [switchMarginDbm] thì mới đổi (chống nhảy qua lại).
  static const int switchConfirmReads = 3;

  /// Cooldown giữa 2 lần báo cùng 1 beacon (tránh mở màn hình liên tục).
  static const Duration antispamCooldown = Duration(seconds: 60);

  /// Cache registry trong bộ nhớ (tải lại khi mở app hoặc hết thời gian này).
  static const Duration registryCacheAge = Duration(minutes: 30);
}

// ─────────────────────────────────────────────────────────────────────────────
//  RSSI BUFFER – trung bình hoá để tránh nhiễu
// ─────────────────────────────────────────────────────────────────────────────

class RssiBuffer {
  final _values = <int>[];
  static const _maxSize = 5; // lấy trung bình 5 lần đọc gần nhất

  void add(int rssi) {
    _values.add(rssi);
    if (_values.length > _maxSize) _values.removeAt(0);
  }

  /// Trung bình RSSI; trả về -100 nếu chưa có giá trị nào.
  int get average =>
      _values.isEmpty ? -100 : _values.reduce((a, b) => a + b) ~/ _values.length;

  bool get hasData => _values.isNotEmpty;

  void clear() => _values.clear();
}

// ─────────────────────────────────────────────────────────────────────────────
//  SWITCH GUARD – chống nhảy qua lại giữa 2 beacon gần nhau
// ─────────────────────────────────────────────────────────────────────────────

/// Khi đang trong vùng một beacon, beacon khác chỉ thay thế khi RSSI trung bình
/// của nó mạnh hơn beacon hiện tại ≥ [BeaconConfig.switchMarginDbm] trong
/// [BeaconConfig.switchConfirmReads] lần đọc liên tiếp. Một lần đọc không đạt
/// thì đếm lại từ đầu.
class BeaconSwitchGuard {
  final Map<String, int> _streaks = {};

  /// [averages] gồm beacon hiện tại (currentKey) và các ứng viên đủ điều kiện.
  /// Trả về key cần chuyển sang, hoặc null nếu chưa đủ điều kiện.
  String? update({
    required String currentKey,
    required Map<String, int> averages,
  }) {
    final current = averages[currentKey];
    if (current == null) return null;

    String? winner;
    var winnerAvg = -999;
    for (final entry in averages.entries) {
      if (entry.key == currentKey) continue;
      // Beacon mới phải mạnh hơn rõ rệt VÀ đạt ngưỡng vào vùng (tránh nhảy sang beacon cũng đang yếu).
      if (entry.value >= current + BeaconConfig.switchMarginDbm &&
          entry.value >= BeaconConfig.rssiEnter) {
        final streak = (_streaks[entry.key] ?? 0) + 1;
        _streaks[entry.key] = streak;
        if (streak >= BeaconConfig.switchConfirmReads && entry.value > winnerAvg) {
          winner = entry.key;
          winnerAvg = entry.value;
        }
      } else {
        _streaks.remove(entry.key);
      }
    }
    if (winner != null) _streaks.clear();
    return winner;
  }

  void reset() => _streaks.clear();
}

// ─────────────────────────────────────────────────────────────────────────────
//  MODELS
// ─────────────────────────────────────────────────────────────────────────────

/// Một beacon trong registry của Backend (GET /api/ibeacons/registry).
class RegistryBeacon {
  final int id;
  final String uuid;
  final int major;
  final int minor;

  /// Hiện vật được gán; null = beacon chưa gán. W4: mở chi tiết bằng
  /// GET /api/artifacts/{artifactId}?lang=vi|en (Docs/api/beacon-scan-flow.md).
  final int? artifactId;
  final String? artifactName;
  final String? siteName;
  final int? siteId;

  /// Vị trí beacon trên sơ đồ Web Admin (US13); null = chưa đặt. Bản đồ app dùng cho marker hiện vật (US03).
  final double? posX;
  final double? posY;

  const RegistryBeacon({
    required this.id,
    required this.uuid,
    required this.major,
    required this.minor,
    this.artifactId,
    this.artifactName,
    this.siteName,
    this.siteId,
    this.posX,
    this.posY,
  });

  factory RegistryBeacon.fromJson(Map<String, dynamic> json) {
    return RegistryBeacon(
      id: (json['id'] as num).toInt(),
      uuid: json['uuid'].toString().toUpperCase(),
      major: (json['major'] as num).toInt(),
      minor: (json['minor'] as num).toInt(),
      artifactId: (json['artifactId'] as num?)?.toInt(),
      artifactName: json['artifactName']?.toString(),
      siteName: json['siteName']?.toString(),
      siteId: (json['siteId'] as num?)?.toInt(),
      posX: (json['posX'] as num?)?.toDouble(),
      posY: (json['posY'] as num?)?.toDouble(),
    );
  }

  String get key => beaconKey(uuid, major, minor);
}

/// Một beacon vừa quét được từ BLE.
class ScannedBeacon {
  final String uuid;
  final int major;
  final int minor;
  final int rssi;

  /// Khoảng cách ước lượng (mét). iOS trả -1 nếu không đo được.
  final double accuracy;
  final DateTime lastSeen;

  const ScannedBeacon({
    required this.uuid,
    required this.major,
    required this.minor,
    required this.rssi,
    required this.accuracy,
    required this.lastSeen,
  });

  static ScannedBeacon? fromIosSample(Map<Object?, Object?> sample) {
    final uuid = sample['uuid'];
    final major = sample['major'];
    final minor = sample['minor'];
    final rssi = sample['rssi'];
    if (uuid is! String ||
        major is! int ||
        minor is! int ||
        rssi is! int ||
        rssi >= 0) {
      return null;
    }
    final accuracy = sample['accuracy'];
    return ScannedBeacon(
      uuid: uuid.toUpperCase(),
      major: major,
      minor: minor,
      rssi: rssi,
      accuracy: accuracy is num && accuracy.isFinite ? accuracy.toDouble() : -1,
      lastSeen: DateTime.now(),
    );
  }

  String get key => beaconKey(uuid, major, minor);
}

String beaconKey(String uuid, int major, int minor) {
  return '${uuid.toUpperCase()}-$major-$minor';
}

// ─────────────────────────────────────────────────────────────────────────────
//  BEACON SERVICE
// ─────────────────────────────────────────────────────────────────────────────

/// Quét iBeacon và tải registry từ Backend. Android đọc gói BLE, iOS dùng Core Location.
///
/// iBeacon là gói quảng bá BLE của Apple (company ID 0x004C) với
/// cấu trúc: 0x02 0x15 | UUID (16 byte) | Major (2) | Minor (2) | TX Power (1).
class BeaconService {
  BeaconService._();

  static const Duration _timeout = Duration(seconds: 10);
  static const int _appleCompanyId = 0x004C;
  static const int _iBeaconLength = 23;

  // ── Registry cache (RAM + SharedPreferences, 30 phút) ───────────────────

  static const String _prefsKey = 'sh_ibeacon_registry';
  static const String _prefsTimeKey = 'sh_ibeacon_registry_time';

  static List<RegistryBeacon>? _cachedRegistry;
  static DateTime? _cacheTime;
  static String? _registryServer;

  /// Lấy registry: RAM (còn hạn) → API → đĩa (nếu API lỗi).
  /// Gọi khi mở app và mỗi 30 phút.
  static Future<List<RegistryBeacon>> getRegistry({
    bool forceRefresh = false,
  }) async {
    final server = AuthService.baseUrl;
    final prefix = AuthService.serverStoragePrefix;
    if (_registryServer != server) {
      _registryServer = server;
      _cachedRegistry = null;
      _cacheTime = null;
    }
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedRegistry != null &&
        _cacheTime != null &&
        now.difference(_cacheTime!) < BeaconConfig.registryCacheAge) {
      return _cachedRegistry!;
    }

    try {
      final fresh = await fetchRegistry();
      if (AuthService.baseUrl != server) return fresh;
      _cachedRegistry = fresh;
      _cacheTime = now;
      await _persistRegistry(fresh, now, prefix);
      return fresh;
    } catch (e) {
      if (AuthService.baseUrl != server) rethrow;
      // API lỗi: dùng RAM hoặc đĩa nếu còn
      if (_cachedRegistry != null) return _cachedRegistry!;
      final disk = await _loadPersistedRegistry(prefix, server);
      if (AuthService.baseUrl != server) rethrow;
      if (disk != null && disk.isNotEmpty) {
        _cachedRegistry = disk;
        return disk;
      }
      rethrow;
    }
  }

  static Future<void> _persistRegistry(
    List<RegistryBeacon> items,
    DateTime at,
    String prefix,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = items
          .map((b) => {
                'id': b.id,
                'uuid': b.uuid,
                'major': b.major,
                'minor': b.minor,
                'artifactId': b.artifactId,
                'artifactName': b.artifactName,
                'siteName': b.siteName,
                'siteId': b.siteId,
                'posX': b.posX,
                'posY': b.posY,
              })
          .toList();
      await prefs.setString('$prefix$_prefsKey', jsonEncode(jsonList));
      await prefs.setString('$prefix$_prefsTimeKey', at.toIso8601String());
    } catch (_) {}
  }

  static Future<List<RegistryBeacon>?> _loadPersistedRegistry(
    String prefix,
    String server,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$prefix$_prefsKey');
      if (raw == null || raw.isEmpty) return null;
      final list = jsonDecode(raw) as List<dynamic>;
      final items = list
          .whereType<Map<String, dynamic>>()
          .map(RegistryBeacon.fromJson)
          .toList();
      final timeRaw = prefs.getString('$prefix$_prefsTimeKey');
      if (timeRaw != null && AuthService.baseUrl == server) {
        _cacheTime = DateTime.tryParse(timeRaw);
      }
      return items;
    } catch (_) {
      return null;
    }
  }

  // ── Fetch registry từ API ───────────────────────────────────────────────

  /// Lấy danh sách beacon ACTIVE từ Backend.
  static Future<List<RegistryBeacon>> fetchRegistry() async {
    final response = await http
        .get(Uri.parse('${AuthService.baseUrl}/api/ibeacons/registry'))
        .timeout(_timeout);
    final body =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(
        body['message'] ?? 'Không tải được registry (mã ${response.statusCode}).',
      );
    }
    final items = body['data'] as List<dynamic>;
    return items
        .map((item) => RegistryBeacon.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  // ── BLE ────────────────────────────────────────────────────────────────

  static const _iosCommands = MethodChannel('smartheritage/beacon');
  static const _iosSamples = EventChannel('smartheritage/beacon/ranging');
  static const _bluetoothOffMessage =
      'Bluetooth đã tắt. Bật Bluetooth để tiếp tục nhận diện hiện vật.';

  static bool get usesIosRanging =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Xin quyền, kiểm tra thiết bị và bật Bluetooth nếu cần.
  ///
  /// [askToTurnOn] = true: hiện hộp thoại hệ thống xin bật Bluetooth — dùng khi người
  /// dùng chủ động mở màn quét hoặc bấm "Thử lại".
  /// [askToTurnOn] = false: chỉ báo lỗi, không hỏi lại — dùng khi app tự quét lại lúc
  /// quay về foreground, tránh hộp thoại hiện lặp vô hạn sau khi người dùng từ chối.
  static Future<void> initialize({bool askToTurnOn = true}) async {
    if (usesIosRanging) {
      await _initializeIos(requestPermissions: askToTurnOn);
      return;
    }
    if (!await FlutterBluePlus.isSupported) {
      throw Exception('Thiết bị không hỗ trợ Bluetooth Low Energy.');
    }

    final permissions = [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ];
    final statuses = askToTurnOn
        ? await permissions.request()
        : {for (final p in permissions) p: await p.status};
    if (statuses.values.any((status) => !status.isGranted)) {
      throw Exception(permissionDeniedMessage);
    }

    // Android: BLE scan cần dịch vụ Định vị (GPS) đang bật, quyền đã cấp chưa đủ
    if (await Permission.locationWhenInUse.serviceStatus == ServiceStatus.disabled) {
      throw Exception('Hãy bật Định vị (GPS) để quét beacon.');
    }

    if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
      if (!askToTurnOn) {
        throw Exception(
            'Bluetooth đã tắt. Bật Bluetooth để tiếp tục nhận diện hiện vật.');
      }
      try {
        await FlutterBluePlus.turnOn();
      } catch (_) {
        // Từ chối hộp thoại bật Bluetooth (FlutterBluePlusException "user rejected")
        // hoặc hết thời gian chờ → báo câu tiếng Việt thay cho thông báo kỹ thuật.
        throw Exception(
            'Bluetooth đã tắt. Bật Bluetooth để tiếp tục nhận diện hiện vật.');
      }
      // Người dùng từ chối hộp thoại → báo ngay, không chờ hết 10 giây.
      if (await FlutterBluePlus.adapterState.first != BluetoothAdapterState.on) {
        throw Exception(
            'Bluetooth đã tắt. Bật Bluetooth để tiếp tục nhận diện hiện vật.');
      }
      await FlutterBluePlus.adapterState
          .where((state) => state == BluetoothAdapterState.on)
          .first
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception(
                'Bluetooth đã tắt. Bật Bluetooth để tiếp tục nhận diện hiện vật.'),
          );
    }
  }

  static Future<void> _initializeIos({required bool requestPermissions}) async {
    final location = await _iosPermission(
      Permission.locationWhenInUse,
      requestPermissions,
    );
    if (!location.isGranted) throw Exception(_iosLocationPermissionMessage);
    if (await Permission.locationWhenInUse.serviceStatus ==
        ServiceStatus.disabled) {
      throw Exception('Bật Dịch vụ định vị của iPhone rồi thử lại.');
    }

    final bluetooth = await _iosPermission(
      Permission.bluetooth,
      requestPermissions,
    );
    if (!bluetooth.isGranted) throw Exception(_iosBluetoothPermissionMessage);

    final state = await _settledAdapterStates().first.timeout(
      const Duration(seconds: 8),
      onTimeout: () => throw Exception('Chưa đọc được trạng thái Bluetooth. Bấm Thử lại.'),
    );
    switch (state) {
      case BluetoothAdapterState.on:
        return;
      case BluetoothAdapterState.unauthorized:
        throw Exception(_iosBluetoothPermissionMessage);
      case BluetoothAdapterState.unavailable:
        throw Exception('Thiết bị không hỗ trợ Bluetooth Low Energy.');
      default:
        throw Exception(_bluetoothOffMessage);
    }
  }

  static Future<PermissionStatus> _iosPermission(
    Permission permission,
    bool request,
  ) {
    if (!request) return permission.status;
    return permission.request().timeout(
      const Duration(seconds: 45),
      onTimeout: () => PermissionStatus.denied,
    );
  }

  static Stream<BluetoothAdapterState> _settledAdapterStates() {
    return FlutterBluePlus.adapterState.where(
      (state) =>
          state == BluetoothAdapterState.on ||
          state == BluetoothAdapterState.off ||
          state == BluetoothAdapterState.unauthorized ||
          state == BluetoothAdapterState.unavailable,
    );
  }

  /// Bắt đầu quét liên tục. Gọi [stopScan] khi thoát màn hình.
  static Future<void> startScan(Iterable<RegistryBeacon> registry) {
    if (usesIosRanging) {
      final uuids = registry.map((beacon) => beacon.uuid.toUpperCase()).toSet();
      return _iosCommands.invokeMethod<void>('start', uuids.toList());
    }
    return FlutterBluePlus.startScan(
      continuousUpdates: true,
      androidUsesFineLocation: true,
    );
  }

  static Future<void> stopScan() => usesIosRanging
      ? _iosCommands.invokeMethod<void>('stop')
      : FlutterBluePlus.stopScan();

  /// Trạng thái Bluetooth theo thời gian thực (true = đang bật).
  static Stream<bool> bluetoothOn() {
    final states =
        usesIosRanging ? _settledAdapterStates() : FlutterBluePlus.adapterState;
    return states.map((state) => state == BluetoothAdapterState.on).distinct();
  }

  /// Bảo W8 (lỗi Minor 14, TC-11/TC-127): bị từ chối quyền thì chỉ "Thử lại" là không đủ —
  /// Android từ chối 2 lần sẽ không hỏi lại nữa, nên phải chỉ đường vào Cài đặt (giống màn Bản đồ).
  static const permissionDeniedMessage =
      'Cần cấp quyền Bluetooth và Vị trí để quét beacon. '
      'Vào Cài đặt → Ứng dụng → Smart Heritage → Quyền để bật, hoặc bấm "Mở Cài đặt".';
  static const _iosLocationPermissionMessage =
      'Cho phép Smart Heritage sử dụng Vị trí khi dùng ứng dụng để quét iBeacon. '
      'Bấm "Mở Cài đặt" để cấp quyền.';
  static const _iosBluetoothPermissionMessage =
      'Cho phép Smart Heritage sử dụng Bluetooth để quét iBeacon. '
      'Bấm "Mở Cài đặt" để cấp quyền.';
  static const _iosPreciseLocationMessage =
      'Bật Vị trí chính xác cho Smart Heritage để quét iBeacon. '
      'Bấm "Mở Cài đặt" rồi chọn Vị trí.';

  /// Lỗi này cần người dùng tự bật quyền trong Cài đặt (màn quét hiện thêm nút "Mở Cài đặt").
  static bool needsAppSettings(String? message) =>
      message == permissionDeniedMessage ||
      message == _iosLocationPermissionMessage ||
      message == _iosBluetoothPermissionMessage ||
      message == _iosPreciseLocationMessage;

  /// Thông báo lỗi gọn cho người dùng (bỏ tiền tố "Exception: " của Dart).
  static String userMessage(Object error) {
    if (error is PlatformException) {
      switch (error.code) {
        case 'location_permission':
          return _iosLocationPermissionMessage;
        case 'precise_location':
          return _iosPreciseLocationMessage;
        case 'ranging_unavailable':
          return 'iBeacon cần iPhone hoặc iPad thật có hỗ trợ tính năng này.';
        case 'ranging_failed':
          return 'iPhone chưa quét được iBeacon. Kiểm tra Bluetooth và Vị trí rồi thử lại.';
      }
    }
    const prefix = 'Exception: ';
    final text = error.toString();
    return text.startsWith(prefix) ? text.substring(prefix.length) : text;
  }

  /// Luồng beacon iBeacon đang thấy. Mỗi lần có kết quả quét mới sẽ phát danh sách hiện tại.
  static Stream<List<ScannedBeacon>> ranging() {
    if (usesIosRanging) {
      return _iosSamples.receiveBroadcastStream().map((event) {
        return (event as List<Object?>)
            .whereType<Map<Object?, Object?>>()
            .map(ScannedBeacon.fromIosSample)
            .whereType<ScannedBeacon>()
            .toList();
      });
    }
    return FlutterBluePlus.scanResults.map((results) {
      return results
          .map((result) => parseIBeacon(
                result.advertisementData.manufacturerData,
                result.rssi,
              ))
          .whereType<ScannedBeacon>()
          .toList();
    });
  }

  /// Phân tích gói iBeacon từ manufacturer data. Trả về null nếu không phải iBeacon.
  static ScannedBeacon? parseIBeacon(
    Map<int, List<int>> manufacturerData,
    int rssi,
  ) {
    final data = manufacturerData[_appleCompanyId];
    if (data == null || data.length < _iBeaconLength) return null;
    if (data[0] != 0x02 || data[1] != 0x15) return null;

    final hex = data
        .sublist(2, 18)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
    final uuid =
        '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
    final major = (data[18] << 8) | data[19];
    final minor = (data[20] << 8) | data[21];
    final txPower = data[22] > 127 ? data[22] - 256 : data[22];
    final distance = math.pow(10, (txPower - rssi) / 20).toDouble();

    return ScannedBeacon(
      uuid: uuid,
      major: major,
      minor: minor,
      rssi: rssi,
      accuracy: distance,
      lastSeen: DateTime.now(),
    );
  }
}
