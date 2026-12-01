import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/core/app_strings.dart';

void main() {
  late AppLangSync sync;

  setUp(() {
    AppLang.set('vi');
    sync = AppLangSync();
  });

  tearDown(() => AppLang.set('vi'));

  group('AppLangSync', () {
    test('mở app khi hồ sơ là en → giao diện chuyển sang tiếng Anh', () {
      sync.apply('en');
      expect(AppLang.current.value, 'en');
    });

    test('hồ sơ là vi → giao diện giữ tiếng Việt', () {
      sync.apply('vi');
      expect(AppLang.current.value, 'vi');
    });

    test('ngôn ngữ khác vi (vd fr) → giao diện dùng tiếng Anh', () {
      sync.apply('fr');
      expect(AppLang.current.value, 'en');
    });

    test('chưa đăng nhập (null) → không đổi giao diện', () {
      AppLang.set('en');
      sync.apply(null);
      expect(AppLang.current.value, 'en');
    });

    test('hồ sơ không đổi thì không ghi đè lựa chọn tạm ở nút VI/EN', () {
      sync.apply('en');
      AppLang.set('vi'); // người dùng bấm nút VI trên Trang chủ
      sync.apply('en'); // thông tin người dùng được làm mới, vẫn là en
      expect(AppLang.current.value, 'vi');
    });

    test('hồ sơ đổi sang ngôn ngữ khác thì áp lại', () {
      sync.apply('en');
      AppLang.set('vi');
      sync.apply('vi'); // hồ sơ đổi en → vi
      expect(AppLang.current.value, 'vi');
      sync.apply('en'); // đổi lại vi → en
      expect(AppLang.current.value, 'en');
    });

    test('đăng xuất rồi đăng nhập lại cùng tài khoản en → áp lại en', () {
      sync.apply('en');
      sync.apply(null); // đăng xuất
      AppLang.set('vi');
      sync.apply('en'); // đăng nhập lại
      expect(AppLang.current.value, 'en');
    });
  });
}
