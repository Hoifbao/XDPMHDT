import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:smartheritage/features/beacon/beacon_service.dart';
import 'package:smartheritage/features/heritage_sites/map_screen.dart';
import 'package:smartheritage/features/auth/auth_service.dart';
import 'package:smartheritage/features/heritage_sites/heritage_site_service.dart';

http.Response _json(String body, int status) => http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<T> _withClient<T>(
  Future<T> Function() body,
  http.Response Function(http.Request) respond,
) {
  return http.runWithClient(body, () => MockClient((r) async => respond(r)));
}

void main() {
  group('Marker hiện vật (US03)', () {
    const site = HeritageSiteItem(id: 1, name: 'Di tích', latitude: 10.0, longitude: 106.0);

    RegistryBeacon beacon(int id, {int siteId = 1, double? posX = 500, double? posY = 350}) =>
        RegistryBeacon(
            id: id, uuid: 'U', major: 1, minor: id,
            artifactId: id, artifactName: 'HV $id',
            siteId: siteId, posX: posX, posY: posY);

    test('(500, 350) là tâm; 200 đơn vị về Đông và Bắc là 100 m', () {
      const center = LatLng(10.0, 106.0);
      expect(beaconLatLng(center, 500, 350), center);
      const distance = Distance();
      final east = beaconLatLng(center, 700, 350);
      final north = beaconLatLng(center, 500, 550);
      expect(east.longitude, greaterThan(center.longitude));
      expect(north.latitude, greaterThan(center.latitude));
      expect(distance.as(LengthUnit.Meter, center, east), closeTo(100, 2));
      expect(distance.as(LengthUnit.Meter, center, north), closeTo(100, 2));
    });

    test('chỉ lấy hiện vật đúng di tích và đã có vị trí', () {
      final points = artifactPointsForSite(site, [
        beacon(1),
        beacon(2, siteId: 9),
        beacon(3, posX: null),
      ]);
      expect(points.map((p) => p.artifactId), [1]);
    });
  });

  group('HeritageSiteService.getAll', () {
    test('200 trả danh sách di tích', () async {
      final list = await _withClient(
        HeritageSiteService.getAll,
        (_) => _json(
          '{"success":true,"data":[{"id":1,"name":"Văn Miếu","latitude":21.02,"longitude":105.83}]}',
          200,
        ),
      );
      expect(list.length, 1);
      expect(list.first.name, 'Văn Miếu');
    });

    test('502 (HTML) báo HeritageSiteLoadException có mã 502', () async {
      await expectLater(
        _withClient(
          HeritageSiteService.getAll,
          (_) => http.Response('<html>Bad Gateway</html>', 502),
        ),
        throwsA(isA<HeritageSiteLoadException>()
            .having((e) => e.statusCode, 'statusCode', 502)),
      );
    });

    test('200 nhưng nội dung là HTML (vd trang cảnh báo) báo FormatException', () async {
      await expectLater(
        _withClient(
          HeritageSiteService.getAll,
          (_) => http.Response('<html>ngrok</html>', 200),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('HeritageSiteService.getNearby', () {
    test('200 trả danh sách kèm khoảng cách', () async {
      final list = await _withClient(
        () => HeritageSiteService.getNearby(lat: 10.77, lng: 106.69),
        (_) => _json(
          '{"data":[{"id":3,"name":"Dinh Độc Lập","latitude":10.77,"longitude":106.69,"distanceKm":1.5}]}',
          200,
        ),
      );
      expect(list.single.distanceKm, 1.5);
    });

    test('lỗi 500 lấy thông báo trong body JSON', () async {
      await expectLater(
        _withClient(
          () => HeritageSiteService.getNearby(lat: 1, lng: 1),
          (_) => _json('{"message":"Lỗi máy chủ nội bộ"}', 500),
        ),
        throwsA(isA<HeritageSiteLoadException>()
            .having((e) => e.statusCode, 'statusCode', 500)
            .having((e) => e.message, 'message', 'Lỗi máy chủ nội bộ')),
      );
    });

    test('lỗi 502 với body HTML dùng câu mặc định kèm mã, không văng FormatException', () async {
      await expectLater(
        _withClient(
          () => HeritageSiteService.getNearby(lat: 1, lng: 1),
          (_) => http.Response('<html>Bad Gateway</html>', 502),
        ),
        throwsA(isA<HeritageSiteLoadException>()
            .having((e) => e.message, 'message', contains('502'))),
      );
    });
  });

  group('HeritageSiteService.describeError', () {
    test('quá thời gian chờ', () {
      expect(
        HeritageSiteService.describeError(TimeoutException('t')),
        contains('quá chậm'),
      );
    });

    test('không kết nối được (ClientException) nêu tên máy chủ', () {
      final msg = HeritageSiteService.describeError(http.ClientException('x'));
      expect(msg, contains('Không kết nối được tới máy chủ'));
      // Tên máy chủ phụ thuộc nền tảng khi chạy test (localhost hoặc 10.0.2.2), nên so với địa chỉ thật của app
      expect(msg, contains(Uri.parse(AuthService.baseUrl).host));
    });

    test('máy chủ lỗi 5xx nêu mã', () {
      final msg = HeritageSiteService.describeError(
        const HeritageSiteLoadException('x', statusCode: 502),
      );
      expect(msg, contains('502'));
      expect(msg, contains('chưa sẵn sàng'));
    });

    test('4xx báo bị từ chối kèm mã', () {
      final msg = HeritageSiteService.describeError(
        const HeritageSiteLoadException('x', statusCode: 404),
      );
      expect(msg, contains('từ chối'));
      expect(msg, contains('404'));
    });

    test('dữ liệu không đọc được (FormatException)', () {
      expect(
        HeritageSiteService.describeError(const FormatException('bad')),
        contains('không đọc được'),
      );
    });

    test('lỗi khác dùng câu mặc định', () {
      expect(
        HeritageSiteService.describeError(Exception('?')),
        contains('Kiểm tra kết nối mạng'),
      );
    });
  });
}
