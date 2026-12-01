import 'package:flutter_test/flutter_test.dart';
import 'package:smartheritage/screens/artifact_list_screen.dart';

ArtifactSummary _a(int id, String location, {String? image}) => ArtifactSummary(
      id: id,
      name: 'Hiện vật $id',
      locationName: location,
      status: 'ACTIVE',
      thumbnailUrl: image,
    );

List<int> _ids(List<ArtifactSummary> list) => list.map((a) => a.id).toList();

void main() {
  group('ArtifactListApi.pickFeatured', () {
    final items = [
      _a(1, 'Văn Miếu', image: 'u1'),
      _a(2, 'Văn Miếu', image: 'u2'),
      _a(3, 'Văn Miếu', image: 'u3'),
      _a(4, 'Hoàng thành', image: 'u4'),
      _a(5, 'Dinh Độc Lập', image: 'u5'),
      _a(6, 'Dinh Độc Lập', image: 'u6'),
      _a(7, 'Bưu điện', image: 'u7'),
    ];

    test('không lấy hiện vật trong excludeIds', () {
      final r = ArtifactListApi.pickFeatured(items, excludeIds: {1, 2}, max: 10);
      expect(_ids(r).contains(1), isFalse);
      expect(_ids(r).contains(2), isFalse);
    });

    test('di tích chưa có thẻ nào đứng trước, lấy lần lượt mỗi di tích một hiện vật', () {
      final r = ArtifactListApi.pickFeatured(items, excludeIds: {1, 2}, max: 4);
      // Văn Miếu đã có thẻ (id 1, 2) nên xếp cuối; vòng 1: Hoàng thành, Dinh Độc Lập, Bưu điện, Văn Miếu
      expect(_ids(r), [4, 5, 7, 3]);
    });

    test('hết vòng 1 thì lấy tiếp hiện vật thứ hai của mỗi di tích', () {
      final r = ArtifactListApi.pickFeatured(items, excludeIds: {1, 2}, max: 6);
      expect(_ids(r), [4, 5, 7, 3, 6]);
    });

    test('ưu tiên hiện vật có ảnh trong cùng một di tích', () {
      final list = [
        _a(5, 'Dinh Độc Lập'),
        _a(6, 'Dinh Độc Lập', image: 'u6'),
      ];
      final r = ArtifactListApi.pickFeatured(list, max: 1);
      expect(_ids(r), [6]);
    });

    test('không vượt quá max', () {
      final r = ArtifactListApi.pickFeatured(items, max: 2);
      expect(r.length, 2);
    });

    test('danh sách rỗng hoặc max = 0 thì trả về rỗng', () {
      expect(ArtifactListApi.pickFeatured(const []), isEmpty);
      expect(ArtifactListApi.pickFeatured(items, max: 0), isEmpty);
    });
  });
}
