import 'dart:async' show TimeoutException;
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/auth_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  MODEL
// ─────────────────────────────────────────────────────────────────────────────

/// Di tích trả về từ GET /api/heritage-sites/nearby hoặc GET /api/heritage-sites.
/// Khớp với NearbyHeritageSiteResponse.java (site-service).
class HeritageSiteItem {
  final int id;
  final String name;
  final String? location;
  final String? mapImageUrl;
  final double? latitude;
  final double? longitude;

  /// Khoảng cách Haversine (km); chỉ có khi gọi /nearby, null khi gọi /all.
  final double? distanceKm;

  const HeritageSiteItem({
    required this.id,
    required this.name,
    this.location,
    this.mapImageUrl,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  factory HeritageSiteItem.fromJson(Map<String, dynamic> json) {
    return HeritageSiteItem(
      id: (json['id'] as num).toInt(),
      name: json['name']?.toString() ?? 'Di tích #${json['id']}',
      location: json['location']?.toString(),
      mapImageUrl: json['mapImageUrl']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
    );
  }

  bool get hasCoords => latitude != null && longitude != null;
}

// ─────────────────────────────────────────────────────────────────────────────
//  SERVICE
// ─────────────────────────────────────────────────────────────────────────────

/// Lỗi gọi site-service: có mã HTTP khi máy chủ trả lỗi.
class HeritageSiteLoadException implements Exception {
  final String message;
  final int? statusCode;

  const HeritageSiteLoadException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Gọi site-service qua Gateway (port 8080). Cả 2 endpoint đều công khai.
class HeritageSiteService {
  HeritageSiteService._();

  static const Duration _timeout = Duration(seconds: 10);

  /// Thông báo cho người dùng theo loại lỗi (quá chậm, không kết nối, máy chủ lỗi, dữ liệu sai).
  static String describeError(Object error) {
    final host = Uri.tryParse(AuthService.baseUrl)?.host ?? '';
    if (error is TimeoutException) {
      return 'Máy chủ phản hồi quá chậm (quá 10 giây). Kiểm tra mạng rồi thử lại.';
    }
    if (error is http.ClientException ||
        error.toString().contains('SocketException')) {
      return 'Không kết nối được tới máy chủ $host. Kiểm tra mạng và địa chỉ máy chủ.';
    }
    if (error is HeritageSiteLoadException) {
      final code = error.statusCode;
      if (code != null && code >= 500) {
        return 'Máy chủ đang lỗi hoặc chưa sẵn sàng (mã $code). Thử lại sau ít phút.';
      }
      if (code != null) {
        return 'Máy chủ từ chối yêu cầu (mã $code).';
      }
    }
    if (error is FormatException) {
      return 'Dữ liệu từ máy chủ không đọc được. Kiểm tra địa chỉ máy chủ rồi thử lại.';
    }
    return 'Không tải được danh sách di tích. Kiểm tra kết nối mạng.';
  }

  /// Lấy thông báo trong body lỗi (nếu là JSON), không thì dùng câu mặc định kèm mã.
  static String _errorMessage(http.Response response) {
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map<String, dynamic> && body['message'] != null) {
        return body['message'].toString();
      }
    } catch (_) {}
    return 'Không tải được di tích (${response.statusCode})';
  }

  /// GET /api/heritage-sites/nearby?lat=&lng=&radius=
  static Future<List<HeritageSiteItem>> getNearby({
    required double lat,
    required double lng,
    double radius = 50,
  }) async {
    final uri = Uri.parse('${AuthService.baseUrl}/api/heritage-sites/nearby')
        .replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
    });
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw HeritageSiteLoadException(
        _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    final body =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final data = body['data'] as List<dynamic>;
    return data
        .map((e) => HeritageSiteItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /api/heritage-sites – toàn bộ danh sách (dùng khi chưa có GPS).
  static Future<List<HeritageSiteItem>> getAll() async {
    final uri = Uri.parse('${AuthService.baseUrl}/api/heritage-sites');
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw HeritageSiteLoadException(
        _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    final List<dynamic> data =
        body is List ? body : (body['data'] as List<dynamic>);
    return data
        .map((e) => HeritageSiteItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
