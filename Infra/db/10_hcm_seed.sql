-- =====================================================================
--  Dữ liệu di tích TP. Hồ Chí Minh - site_db và content_db
--  Ngày tạo: 2026-11-29. Chạy SAU 02_site.sql, 03_content.sql, 09_demo_seed.sql.
--  Thêm 7 di tích (id 3..9) và 21 hiện vật (id 7..27), mỗi hiện vật có bản vi và en.
--  KHÔNG xoá và KHÔNG sửa id 1..6 cũ, nên Test Plan, tag v1.0 và tài liệu đã nộp không lệch.
--  Chạy lại nhiều lần được (ON DUPLICATE KEY UPDATE).
--
--  Nguồn nội dung: Wikipedia (Independence Palace, Saigon Central Post Office, Notre-Dame
--  Cathedral Basilica of Saigon, Bến Thành Market, War Remnants Museum, Thien Hau Temple),
--  Tuổi Trẻ, VnExpress, VTC News, báo Nhân Dân, Vietnam Airlines travel guide, UNESCO tentative list.
--  Toạ độ: Wikipedia. Đối chiếu OpenStreetMap ngày 04/12/2026 (XDPMHDT-133, © OpenStreetMap contributors):
--  Bưu điện lệch khoảng 5 m so với way 39514793 nên giữ nguyên; Củ Chi lệch khoảng 240 m, đã đổi theo
--  khu Địa đạo Bến Đình (way 207074801).
--  Địa chỉ ghi theo tên đường, không ghi phường/quận vì đơn vị hành chính đã sắp xếp lại năm 2025.
--
--  Chưa có ảnh, audio và beacon cho dữ liệu này (thumbnail_url, map_image_url để NULL).
--  Sau khi nạp cần chạy lại NiFi để dim_site, dim_artifact đồng bộ sang analytics_db.
--
--  Nạp vào MySQL đang chạy (PowerShell; KHÔNG dùng "<" hoặc pipe vì sai mã hoá UTF-8):
--      docker cp Infra\db\10_hcm_seed.sql smart_heritage_mysql:/tmp/10_hcm_seed.sql
--      docker exec smart_heritage_mysql sh -c "mysql -uroot -prootpassword123 --default-character-set=utf8mb4 < /tmp/10_hcm_seed.sql"
-- =====================================================================

SET NAMES utf8mb4;

USE site_db;

INSERT INTO heritage_sites (id, name, location, map_image_url, latitude, longitude) VALUES
    (3, 'Dinh Độc Lập (Hội trường Thống Nhất)', '135 Nam Kỳ Khởi Nghĩa, TP. Hồ Chí Minh', NULL, 10.7769444, 106.6952778),
    (4, 'Bưu điện Trung tâm Sài Gòn', '2 Công xã Paris, TP. Hồ Chí Minh', NULL, 10.7800000, 106.7000000),
    (5, 'Nhà thờ Đức Bà Sài Gòn', '01 Công xã Paris, TP. Hồ Chí Minh', NULL, 10.7797200, 106.6991700),
    (6, 'Chợ Bến Thành', 'Quảng trường Quách Thị Trang, Lê Lợi, TP. Hồ Chí Minh', NULL, 10.7725207, 106.6980192),
    (7, 'Bảo tàng Chứng tích Chiến tranh', '28 Võ Văn Tần, TP. Hồ Chí Minh', NULL, 10.7794750, 106.6921320),
    (8, 'Khu di tích địa đạo Củ Chi (Bến Đình)', 'Ấp Bến Đình, Nhuận Đức, Củ Chi, TP. Hồ Chí Minh', NULL, 11.0614130, 106.5276462),
    (9, 'Chùa Bà Thiên Hậu (Hội quán Tuệ Thành)', '710 Nguyễn Trãi, TP. Hồ Chí Minh', NULL, 10.7529111, 106.6611722)
ON DUPLICATE KEY UPDATE name = VALUES(name), location = VALUES(location), latitude = VALUES(latitude), longitude = VALUES(longitude);

USE content_db;

INSERT INTO artifacts (id, site_id, name, artifact_code, category, description, period, status) VALUES
    (7, 3, 'Toà nhà Dinh Độc Lập', 'DDL-01', 'ARCHITECTURE', 'Toà nhà hiện nay do kiến trúc sư Ngô Viết Thụ thiết kế, khởi công ngày 1/7/1962 và khánh thành ngày 31/10/1966, xây trên nền Dinh Norodom cũ. Công trình có hơn 100 phòng, mỗi phòng trang trí theo công năng riêng, kết hợp ngôn ngữ kiến trúc hiện đại với quan niệm thẩm mỹ phương Đông.', 'Khởi công 1/7/1962, khánh thành 31/10/1966', 'ACTIVE'),
    (8, 3, 'Xe tăng ở sân Dinh và sự kiện 30/4/1975', 'DDL-02', 'EXHIBIT', 'Trong khuôn viên Dinh có xe tăng trưng bày. Ngày 30/4/1975, xe tăng số hiệu 843 và 390 tiến vào khuôn viên Dinh Độc Lập, sự kiện đánh dấu thời khắc kết thúc chiến tranh ở miền Nam Việt Nam.', 'Ngày 30/4/1975', 'ACTIVE'),
    (9, 3, 'Triển lãm Từ Dinh Norodom đến Dinh Độc Lập', 'DDL-03', 'EXHIBIT', 'Triển lãm giới thiệu lịch sử khu đất từ Dinh Norodom (1868) đến Dinh Độc Lập (1966). Dinh được công nhận là Di tích lịch sử văn hoá cấp quốc gia năm 1976 và là một trong 10 Di tích quốc gia đặc biệt đầu tiên của Việt Nam năm 2009.', '1868 - 1966', 'ACTIVE'),
    (10, 4, 'Toà nhà Bưu điện Trung tâm', 'BD-01', 'ARCHITECTURE', 'Công trình xây dựng từ năm 1886 đến 1891 thời Pháp thuộc, do kiến trúc sư Marie-Alfred Foulhoux thiết kế. Nhiều người vẫn tin là do Gustave Eiffel thiết kế, nhưng đó là nhầm lẫn phổ biến. Hiện toà nhà vẫn hoạt động như một bưu điện.', 'Xây dựng 1886 - 1891', 'ACTIVE'),
    (11, 4, 'Sảnh chính với mái vòm và quầy gỗ', 'BD-02', 'ARCHITECTURE', 'Bên trong là sảnh lớn với các cửa sổ vòm, kết cấu sắt và dãy quầy giao dịch bằng gỗ. Chiếc đồng hồ phía trên cổng chính và bố cục này thuộc thiết kế của toà nhà hiện nay.', 'Cuối thế kỷ XIX', 'ACTIVE'),
    (12, 4, 'Bản đồ cổ Sài Gòn và chân dung Chủ tịch Hồ Chí Minh', 'BD-03', 'EXHIBIT', 'Trên tường sảnh chính có hai bản đồ cổ vẽ khu vực Sài Gòn từ những năm 1800 và một bức chân dung lớn của Chủ tịch Hồ Chí Minh. Cạnh đó còn các cabin điện thoại gỗ kiểu cũ.', 'Thế kỷ XIX', 'ACTIVE'),
    (13, 5, 'Hai tháp chuông và dàn chuông đồng', 'NTDB-01', 'ARCHITECTURE', 'Nhà thờ được xây từ năm 1863 đến 1880 theo phong cách Romanesque. Hai tháp chuông cao khoảng 58 m, đỉnh có ngọn tháp nhọn bằng sắt. Dàn sáu chuông đồng nặng gần 30 tấn được đúc tại Pháp năm 1879.', 'Xây dựng 1863 - 1880', 'ACTIVE'),
    (14, 5, 'Gạch đỏ ốp mặt ngoài', 'NTDB-02', 'ARCHITECTURE', 'Vật liệu xây dựng được đưa từ Pháp sang, trong đó gạch ốp mặt ngoài đặt làm tại xưởng ở Marseille. Mặt ngoài không trát vữa nên giữ nguyên màu gạch đỏ.', 'Cuối thế kỷ XIX', 'ACTIVE'),
    (15, 5, 'Tượng Đức Mẹ Hoà Bình', 'NTDB-03', 'STATUE', 'Tượng được đặt trước nhà thờ năm 1959, làm phép ngày 17/2/1959, đặt làm từ Roma. Từ đó người dân quen gọi nơi này là Nhà thờ Đức Bà. Trên bệ tượng có dòng chữ MCMLIX, nghĩa là năm 1959.', 'Đặt năm 1959', 'ACTIVE'),
    (16, 6, 'Công trình chợ Bến Thành', 'CBT-01', 'ARCHITECTURE', 'Chợ hiện nay khởi công năm 1912 và hoàn thành năm 1914, thay cho chợ cũ. Tổng diện tích sàn khoảng 13.056 m2. Ngày 20/11/2024, Chủ tịch UBND TP.HCM ra quyết định xếp hạng chợ là di tích kiến trúc nghệ thuật cấp thành phố.', 'Khởi công 1912, hoàn thành 1914', 'ACTIVE'),
    (17, 6, 'Tháp đồng hồ cổng Nam', 'CBT-02', 'ARCHITECTURE', 'Cổng Nam nằm trên đường Lê Lợi, đối diện công viên Quách Thị Trang, là cổng chính của chợ. Tháp đồng hồ ba mặt trên cổng là biểu tượng quen thuộc của chợ và của thành phố.', '1912 - 1914', 'ACTIVE'),
    (18, 6, 'Bốn cổng chợ và các khu hàng', 'CBT-03', 'LANDMARK', 'Chợ có bốn cổng chính, các cổng được nâng cấp năm 1952 và nội thất được cải tạo năm 1985. Thực phẩm tươi sống ở khu giữa và phía sau, hàng khô và quần áo ở các lối ngoài, quà lưu niệm tập trung gần cổng Nam.', 'Cải tạo 1952, 1985', 'ACTIVE'),
    (19, 7, 'Khu trưng bày vũ khí, khí tài ngoài trời', 'BTCT-01', 'EXHIBIT', 'Sân trong và sân ngoài trưng bày khí tài quân sự thời chiến tranh, như xe tăng M48 Patton, máy bay A-37 Dragonfly, F-5A, A-1 Skyraider và xe thiết giáp M113.', 'Thế kỷ XX', 'ACTIVE'),
    (20, 7, 'Chuồng cọp Côn Đảo', 'BTCT-02', 'EXHIBIT', 'Tầng hai giới thiệu hệ thống nhà tù thời Việt Nam Cộng hoà, trọng tâm là mô hình chuồng cọp ở đảo Côn Sơn (nay là Côn Đảo), nơi từng giam giữ tù nhân chính trị trong chiến tranh. Nội dung trưng bày có thể gây khó chịu cho một số khách.', 'Thế kỷ XX', 'ACTIVE'),
    (21, 7, 'Lịch sử và tên gọi của bảo tàng', 'BTCT-03', 'LANDMARK', 'Bảo tàng mở ngày 4/9/1975 với tên Nhà trưng bày tội ác Mỹ - Ngụy, năm 1990 đổi thành Nhà trưng bày tội ác chiến tranh xâm lược và năm 1995 mang tên Bảo tàng Chứng tích Chiến tranh như hiện nay. Địa chỉ 28 Võ Văn Tần.', 'Mở cửa 4/9/1975', 'ACTIVE'),
    (22, 8, 'Hệ thống địa đạo nhiều tầng', 'DDCC-01', 'MONUMENT', 'Địa đạo bắt đầu từ năm 1948 ở hai xã Tân Phú Trung và Phước Vĩnh An, mở rộng dần và đến năm 1968 hình thành hệ thống dài khoảng 250 km theo số liệu chính thức. Các tầng hầm nằm sâu khoảng 3 đến 10 m dưới mặt đất.', 'Từ năm 1948 đến 1968', 'ACTIVE'),
    (23, 8, 'Bếp Hoàng Cầm', 'DDCC-02', 'EXHIBIT', 'Bếp Hoàng Cầm ra đời từ chiến dịch Hoà Bình (1951 - 1952) và phổ biến trong chiến dịch Điện Biên Phủ. Bếp dã chiến này làm tan loãng khói khi nấu ăn để tránh bị máy bay phát hiện từ trên cao.', 'Từ 1951 - 1952', 'ACTIVE'),
    (24, 8, 'Cửa hầm bí mật và khu sinh hoạt dưới lòng đất', 'DDCC-03', 'MONUMENT', 'Cửa hầm được ngụy trang trên mặt đất, gần như không thể nhận ra khi đóng. Bên trong hệ thống có bệnh xá, bếp ăn, giếng nước, kho vũ khí và lương thực, khu hội họp và nơi trú ẩn.', 'Thế kỷ XX', 'ACTIVE'),
    (25, 9, 'Hội quán Tuệ Thành - chùa Bà Thiên Hậu', 'TH-01', 'ARCHITECTURE', 'Chùa được xây khoảng năm 1760 bởi cộng đồng người Hoa gốc Quảng Đông; Tuệ Thành là tên cũ của Quảng Châu. Chùa thờ Thiên Hậu Thánh Mẫu, bố cục theo hình chữ Quốc, mái trang trí hình nhân gốm sứ. Năm 1993 chùa được công nhận là Di tích kiến trúc nghệ thuật cấp quốc gia.', 'Khoảng năm 1760', 'ACTIVE'),
    (26, 9, 'Hương vòng treo trần chính điện', 'TH-02', 'EXHIBIT', 'Người Hoa thường thắp những cây hương lớn và treo hương vòng trên trần chính điện. Du khách có thể tài trợ một vòng nhang kèm thẻ giấy ghi tên và lời cầu nguyện.', 'Truyền thống', 'ACTIVE'),
    (27, 9, 'Đại hồng chung và bộ lư pháp lam', 'TH-03', 'EXHIBIT', 'Hội quán còn lưu giữ đại hồng chung và bộ lư pháp lam đề Đạo Quang năm thứ 10, tức năm 1830. Gia Định thành thông chí, soạn khoảng năm 1820, đã nhắc đến Hội quán Tuệ Thành.', 'Đạo Quang năm thứ 10 (1830)', 'ACTIVE')
ON DUPLICATE KEY UPDATE site_id = VALUES(site_id), name = VALUES(name), category = VALUES(category), description = VALUES(description), period = VALUES(period), status = VALUES(status);

ALTER TABLE artifacts AUTO_INCREMENT = 28;

INSERT INTO artifact_contents (artifact_id, language_code, title, description) VALUES
    (7, 'vi', 'Toà nhà Dinh Độc Lập', 'Toà nhà hiện nay do kiến trúc sư Ngô Viết Thụ thiết kế, khởi công ngày 1/7/1962 và khánh thành ngày 31/10/1966, xây trên nền Dinh Norodom cũ. Công trình có hơn 100 phòng, mỗi phòng trang trí theo công năng riêng, kết hợp ngôn ngữ kiến trúc hiện đại với quan niệm thẩm mỹ phương Đông.'),
    (7, 'en', 'Independence Palace building', 'The present building was designed by architect Ngô Viết Thụ. Construction began on 1 July 1962 and it was inaugurated on 31 October 1966, on the site of the former Norodom Palace. It has more than 100 rooms, each decorated for its own purpose, combining modern architecture with Eastern aesthetic ideas.'),
    (8, 'vi', 'Xe tăng ở sân Dinh và sự kiện 30/4/1975', 'Trong khuôn viên Dinh có xe tăng trưng bày. Ngày 30/4/1975, xe tăng số hiệu 843 và 390 tiến vào khuôn viên Dinh Độc Lập, sự kiện đánh dấu thời khắc kết thúc chiến tranh ở miền Nam Việt Nam.'),
    (8, 'en', 'Tank in the palace grounds and 30 April 1975', 'A tank is displayed in the palace grounds. On 30 April 1975, tanks numbered 843 and 390 entered the grounds of Independence Palace, an event that marked the end of the war in southern Vietnam.'),
    (9, 'vi', 'Triển lãm Từ Dinh Norodom đến Dinh Độc Lập', 'Triển lãm giới thiệu lịch sử khu đất từ Dinh Norodom (1868) đến Dinh Độc Lập (1966). Dinh được công nhận là Di tích lịch sử văn hoá cấp quốc gia năm 1976 và là một trong 10 Di tích quốc gia đặc biệt đầu tiên của Việt Nam năm 2009.'),
    (9, 'en', 'From Norodom Palace to Independence Palace', 'The exhibition traces the history of the site from Norodom Palace (1868) to Independence Palace (1966). The palace was recognised as a national historical and cultural relic in 1976 and as one of Vietnams first 10 special national monuments in 2009.'),
    (10, 'vi', 'Toà nhà Bưu điện Trung tâm', 'Công trình xây dựng từ năm 1886 đến 1891 thời Pháp thuộc, do kiến trúc sư Marie-Alfred Foulhoux thiết kế. Nhiều người vẫn tin là do Gustave Eiffel thiết kế, nhưng đó là nhầm lẫn phổ biến. Hiện toà nhà vẫn hoạt động như một bưu điện.'),
    (10, 'en', 'Central Post Office building', 'Built between 1886 and 1891 under French rule and designed by architect Marie-Alfred Foulhoux. It is often credited to Gustave Eiffel, but that is a common misattribution. The building still works as a post office today.'),
    (11, 'vi', 'Sảnh chính với mái vòm và quầy gỗ', 'Bên trong là sảnh lớn với các cửa sổ vòm, kết cấu sắt và dãy quầy giao dịch bằng gỗ. Chiếc đồng hồ phía trên cổng chính và bố cục này thuộc thiết kế của toà nhà hiện nay.'),
    (11, 'en', 'Main hall with vaulted ceiling and wooden counters', 'Inside is a large hall with arched windows, an iron structure and rows of wooden service counters. The clock above the main entrance and this layout belong to the present design of the building.'),
    (12, 'vi', 'Bản đồ cổ Sài Gòn và chân dung Chủ tịch Hồ Chí Minh', 'Trên tường sảnh chính có hai bản đồ cổ vẽ khu vực Sài Gòn từ những năm 1800 và một bức chân dung lớn của Chủ tịch Hồ Chí Minh. Cạnh đó còn các cabin điện thoại gỗ kiểu cũ.'),
    (12, 'en', 'Old maps of Saigon and portrait of President Ho Chi Minh', 'On the walls of the main hall hang two old maps of the Saigon area from the 1800s and a large portrait of President Ho Chi Minh. Old-style wooden telephone booths stand nearby.'),
    (13, 'vi', 'Hai tháp chuông và dàn chuông đồng', 'Nhà thờ được xây từ năm 1863 đến 1880 theo phong cách Romanesque. Hai tháp chuông cao khoảng 58 m, đỉnh có ngọn tháp nhọn bằng sắt. Dàn sáu chuông đồng nặng gần 30 tấn được đúc tại Pháp năm 1879.'),
    (13, 'en', 'Twin bell towers and bronze bells', 'The cathedral was built from 1863 to 1880 in the Romanesque style. The two bell towers are about 58 m tall and topped with iron spires. A set of six bronze bells weighing nearly 30 tonnes was cast in France in 1879.'),
    (14, 'vi', 'Gạch đỏ ốp mặt ngoài', 'Vật liệu xây dựng được đưa từ Pháp sang, trong đó gạch ốp mặt ngoài đặt làm tại xưởng ở Marseille. Mặt ngoài không trát vữa nên giữ nguyên màu gạch đỏ.'),
    (14, 'en', 'Red brick facade', 'The building materials were brought from France, and the facing bricks were made to order at a workshop in Marseille. The exterior is left unplastered, so the red brick shows.'),
    (15, 'vi', 'Tượng Đức Mẹ Hoà Bình', 'Tượng được đặt trước nhà thờ năm 1959, làm phép ngày 17/2/1959, đặt làm từ Roma. Từ đó người dân quen gọi nơi này là Nhà thờ Đức Bà. Trên bệ tượng có dòng chữ MCMLIX, nghĩa là năm 1959.'),
    (15, 'en', 'Our Lady of Peace statue', 'The statue was placed in front of the cathedral in 1959 and blessed on 17 February 1959; it was ordered from Rome. Since then people have commonly called the church Notre-Dame. The base carries the inscription MCMLIX, meaning 1959.'),
    (16, 'vi', 'Công trình chợ Bến Thành', 'Chợ hiện nay khởi công năm 1912 và hoàn thành năm 1914, thay cho chợ cũ. Tổng diện tích sàn khoảng 13.056 m2. Ngày 20/11/2024, Chủ tịch UBND TP.HCM ra quyết định xếp hạng chợ là di tích kiến trúc nghệ thuật cấp thành phố.'),
    (16, 'en', 'Ben Thanh Market building', 'The present market began construction in 1912 and was completed in 1914, replacing the earlier market. Its total floor area is about 13,056 m2. On 20 November 2024 the Chairman of the HCMC Peoples Committee ranked the market as a city-level architectural and artistic relic.'),
    (17, 'vi', 'Tháp đồng hồ cổng Nam', 'Cổng Nam nằm trên đường Lê Lợi, đối diện công viên Quách Thị Trang, là cổng chính của chợ. Tháp đồng hồ ba mặt trên cổng là biểu tượng quen thuộc của chợ và của thành phố.'),
    (17, 'en', 'South Gate clock tower', 'The South Gate faces Le Loi Street opposite Quach Thi Trang Park and is the main entrance of the market. The three-faced clock tower above it is a well-known symbol of the market and of the city.'),
    (18, 'vi', 'Bốn cổng chợ và các khu hàng', 'Chợ có bốn cổng chính, các cổng được nâng cấp năm 1952 và nội thất được cải tạo năm 1985. Thực phẩm tươi sống ở khu giữa và phía sau, hàng khô và quần áo ở các lối ngoài, quà lưu niệm tập trung gần cổng Nam.'),
    (18, 'en', 'Four gates and trading zones', 'The market has four main gates; the gates were upgraded in 1952 and the interior renovated in 1985. Fresh food is sold in the middle and rear, dry goods and clothing along the outer aisles, and souvenirs near the South Gate.'),
    (19, 'vi', 'Khu trưng bày vũ khí, khí tài ngoài trời', 'Sân trong và sân ngoài trưng bày khí tài quân sự thời chiến tranh, như xe tăng M48 Patton, máy bay A-37 Dragonfly, F-5A, A-1 Skyraider và xe thiết giáp M113.'),
    (19, 'en', 'Outdoor display of military equipment', 'The courtyards display military equipment from the war, such as the M48 Patton tank, A-37 Dragonfly, F-5A and A-1 Skyraider aircraft and the M113 armoured personnel carrier.'),
    (20, 'vi', 'Chuồng cọp Côn Đảo', 'Tầng hai giới thiệu hệ thống nhà tù thời Việt Nam Cộng hoà, trọng tâm là mô hình chuồng cọp ở đảo Côn Sơn (nay là Côn Đảo), nơi từng giam giữ tù nhân chính trị trong chiến tranh. Nội dung trưng bày có thể gây khó chịu cho một số khách.'),
    (20, 'en', 'Con Dao tiger cages', 'The second floor documents the prison system of the Republic of Vietnam, centred on the tiger cage model from Con Son Island (now Con Dao), where political prisoners were held during the war. Some of the content may be disturbing to some visitors.'),
    (21, 'vi', 'Lịch sử và tên gọi của bảo tàng', 'Bảo tàng mở ngày 4/9/1975 với tên Nhà trưng bày tội ác Mỹ - Ngụy, năm 1990 đổi thành Nhà trưng bày tội ác chiến tranh xâm lược và năm 1995 mang tên Bảo tàng Chứng tích Chiến tranh như hiện nay. Địa chỉ 28 Võ Văn Tần.'),
    (21, 'en', 'History and names of the museum', 'The museum opened on 4 September 1975 as the Exhibition House for US and Puppet Crimes, was renamed Exhibition House for Crimes of War and Aggression in 1990, and took its present name, War Remnants Museum, in 1995. It is at 28 Vo Van Tan Street.'),
    (22, 'vi', 'Hệ thống địa đạo nhiều tầng', 'Địa đạo bắt đầu từ năm 1948 ở hai xã Tân Phú Trung và Phước Vĩnh An, mở rộng dần và đến năm 1968 hình thành hệ thống dài khoảng 250 km theo số liệu chính thức. Các tầng hầm nằm sâu khoảng 3 đến 10 m dưới mặt đất.'),
    (22, 'en', 'Multi-level tunnel network', 'The tunnels began in 1948 in the communes of Tan Phu Trung and Phuoc Vinh An and spread over time; by 1968 the network was about 250 km long according to official figures. The levels lie roughly 3 to 10 m underground.'),
    (23, 'vi', 'Bếp Hoàng Cầm', 'Bếp Hoàng Cầm ra đời từ chiến dịch Hoà Bình (1951 - 1952) và phổ biến trong chiến dịch Điện Biên Phủ. Bếp dã chiến này làm tan loãng khói khi nấu ăn để tránh bị máy bay phát hiện từ trên cao.'),
    (23, 'en', 'Hoang Cam stove', 'The Hoang Cam stove appeared in the Hoa Binh campaign (1951 - 1952) and became common in the Dien Bien Phu campaign. This field stove dispersed the smoke from cooking so aircraft could not spot it from above.'),
    (24, 'vi', 'Cửa hầm bí mật và khu sinh hoạt dưới lòng đất', 'Cửa hầm được ngụy trang trên mặt đất, gần như không thể nhận ra khi đóng. Bên trong hệ thống có bệnh xá, bếp ăn, giếng nước, kho vũ khí và lương thực, khu hội họp và nơi trú ẩn.'),
    (24, 'en', 'Hidden entrance and underground living areas', 'The tunnel entrances were camouflaged at ground level and almost undetectable when closed. Inside the network are a hospital, kitchens, wells, weapon and food stores, meeting rooms and shelters.'),
    (25, 'vi', 'Hội quán Tuệ Thành - chùa Bà Thiên Hậu', 'Chùa được xây khoảng năm 1760 bởi cộng đồng người Hoa gốc Quảng Đông; Tuệ Thành là tên cũ của Quảng Châu. Chùa thờ Thiên Hậu Thánh Mẫu, bố cục theo hình chữ Quốc, mái trang trí hình nhân gốm sứ. Năm 1993 chùa được công nhận là Di tích kiến trúc nghệ thuật cấp quốc gia.'),
    (25, 'en', 'Tue Thanh Assembly Hall - Thien Hau Temple', 'The temple was built around 1760 by the Cantonese Chinese community; Tue Thanh is the old name of Guangzhou. It venerates the goddess Thien Hau (Mazu), follows a Quoc (character) layout and has ceramic figures on its roofs. In 1993 it was recognised as a national architectural and artistic relic.'),
    (26, 'vi', 'Hương vòng treo trần chính điện', 'Người Hoa thường thắp những cây hương lớn và treo hương vòng trên trần chính điện. Du khách có thể tài trợ một vòng nhang kèm thẻ giấy ghi tên và lời cầu nguyện.'),
    (26, 'en', 'Hanging incense coils in the main hall', 'Chinese worshippers often light large incense sticks and hang incense coils from the ceiling of the main hall. Visitors can sponsor a coil that comes with a paper tag bearing a name and a prayer.'),
    (27, 'vi', 'Đại hồng chung và bộ lư pháp lam', 'Hội quán còn lưu giữ đại hồng chung và bộ lư pháp lam đề Đạo Quang năm thứ 10, tức năm 1830. Gia Định thành thông chí, soạn khoảng năm 1820, đã nhắc đến Hội quán Tuệ Thành.'),
    (27, 'en', 'Great bell and cloisonne incense burners', 'The hall still keeps a great bell and a set of cloisonne incense burners inscribed with the tenth year of Dao Quang, that is 1830. The Gia Dinh Thanh Thong Chi, compiled around 1820, already mentions the Tue Thanh Assembly Hall.')
ON DUPLICATE KEY UPDATE title = VALUES(title), description = VALUES(description);
