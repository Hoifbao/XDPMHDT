import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartheritage/features/auth/auth_service.dart';

/// XDPMHDT-123: AuthService.updateProfile gọi PUT /api/auth/me và cập nhật người dùng hiện tại.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const user = AuthUser(
    userId: 2,
    username: 'visitor_an',
    email: 'visitor_an@example.com',
    fullName: 'Nguyễn An',
    role: 'VISITOR',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AuthService.init();
    AuthService.currentUser.value = user;
  });

  tearDown(() => AuthService.currentUser.value = null);

  test('gửi đúng PUT /api/auth/me, chỉ kèm trường được truyền, rồi cập nhật hồ sơ', () async {
    late http.Request sent;
    final result = await http.runWithClient(
      () => AuthService.updateProfile(fullName: '  Trần Bình ', preferredLanguage: 'en'),
      () => MockClient((request) async {
        sent = request;
        return http.Response.bytes(
          utf8.encode(jsonEncode({
            'userId': 2,
            'username': 'visitor_an',
            'email': 'visitor_an@example.com',
            'fullName': 'Trần Bình',
            'role': 'VISITOR',
            'preferredLanguage': 'en',
          })),
          200,
        );
      }),
    );

    expect(sent.method, 'PUT');
    expect(sent.url.path, '/api/auth/me');
    expect(jsonDecode(sent.body), {'fullName': 'Trần Bình', 'preferredLanguage': 'en'});
    expect(result.containsKey('error'), isFalse);
    expect(AuthService.currentUser.value?.fullName, 'Trần Bình');
    expect(AuthService.preferredLanguage, 'en');
  });

  test('chỉ đổi ngôn ngữ thì không gửi fullName', () async {
    late http.Request sent;
    await http.runWithClient(
      () => AuthService.updateProfile(preferredLanguage: 'en'),
      () => MockClient((request) async {
        sent = request;
        return http.Response('{"userId":2,"username":"visitor_an","preferredLanguage":"en"}', 200);
      }),
    );
    expect(jsonDecode(sent.body), {'preferredLanguage': 'en'});
  });

  test('server báo 400 thì trả error và giữ nguyên hồ sơ cũ', () async {
    final result = await http.runWithClient(
      () => AuthService.updateProfile(preferredLanguage: 'tiếng việt'),
      () => MockClient((request) async => http.Response.bytes(
            utf8.encode('{"message":"Ngôn ngữ không hợp lệ (ví dụ: vi, en, pt-br)!"}'),
            400,
          )),
    );
    expect(result['error'], 'Ngôn ngữ không hợp lệ (ví dụ: vi, en, pt-br)!');
    expect(AuthService.currentUser.value?.preferredLanguage, 'vi');
  });

  test('chưa đăng nhập thì không gọi mạng', () async {
    AuthService.currentUser.value = null;
    var called = false;
    final result = await http.runWithClient(
      () => AuthService.updateProfile(fullName: 'An'),
      () => MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      }),
    );
    expect(called, isFalse);
    expect(result['error'], 'Bạn chưa đăng nhập.');
  });
}
