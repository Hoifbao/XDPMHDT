-- =====================================================================
--  beacon_db - beacon-service | XDPMHDT-126
--  Seed 21 iBeacon cho 7 di tích TP.HCM (site 3-9) / 21 hiện vật (artifact 7-27)
--  trong Infra/db/10_hcm_seed.sql.
--  Quy ước: UUID dự án; major = id di tích; minor = thứ tự hiện vật trong di tích (1-3);
--  id ibeacons 5-25 (1-4 là dữ liệu mẫu cũ); x/y và pin để NULL (chưa đo thực tế).
--  Chạy lại được (ON DUPLICATE KEY UPDATE theo uuid+major+minor).
--  Nạp: docker cp Infra/db/11_hcm_beacon_seed.sql smart_heritage_mysql:/tmp/
--       docker exec smart_heritage_mysql sh -c "mysql -uroot -prootpassword123 --default-character-set=utf8mb4 < /tmp/11_hcm_beacon_seed.sql"
--  App cache registry 30 phút: khởi động lại app để thấy beacon mới.
-- =====================================================================
USE beacon_db;
SET NAMES utf8mb4;

INSERT INTO ibeacons (id, site_id, artifact_id, uuid, major, minor, status) VALUES
    (5, 3, 7, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 3, 1, 'ACTIVE'),  -- Dinh Độc Lập #1
    (6, 3, 8, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 3, 2, 'ACTIVE'),  -- Dinh Độc Lập #2
    (7, 3, 9, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 3, 3, 'ACTIVE'),  -- Dinh Độc Lập #3
    (8, 4, 10, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 4, 1, 'ACTIVE'),  -- Bưu điện Trung tâm #1
    (9, 4, 11, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 4, 2, 'ACTIVE'),  -- Bưu điện Trung tâm #2
    (10, 4, 12, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 4, 3, 'ACTIVE'),  -- Bưu điện Trung tâm #3
    (11, 5, 13, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 5, 1, 'ACTIVE'),  -- Nhà thờ Đức Bà #1
    (12, 5, 14, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 5, 2, 'ACTIVE'),  -- Nhà thờ Đức Bà #2
    (13, 5, 15, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 5, 3, 'ACTIVE'),  -- Nhà thờ Đức Bà #3
    (14, 6, 16, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 6, 1, 'ACTIVE'),  -- Chợ Bến Thành #1
    (15, 6, 17, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 6, 2, 'ACTIVE'),  -- Chợ Bến Thành #2
    (16, 6, 18, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 6, 3, 'ACTIVE'),  -- Chợ Bến Thành #3
    (17, 7, 19, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 7, 1, 'ACTIVE'),  -- Bảo tàng Chứng tích Chiến tranh #1
    (18, 7, 20, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 7, 2, 'ACTIVE'),  -- Bảo tàng Chứng tích Chiến tranh #2
    (19, 7, 21, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 7, 3, 'ACTIVE'),  -- Bảo tàng Chứng tích Chiến tranh #3
    (20, 8, 22, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 8, 1, 'ACTIVE'),  -- Địa đạo Củ Chi (Bến Đình) #1
    (21, 8, 23, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 8, 2, 'ACTIVE'),  -- Địa đạo Củ Chi (Bến Đình) #2
    (22, 8, 24, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 8, 3, 'ACTIVE'),  -- Địa đạo Củ Chi (Bến Đình) #3
    (23, 9, 25, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 9, 1, 'ACTIVE'),  -- Chùa Bà Thiên Hậu #1
    (24, 9, 26, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 9, 2, 'ACTIVE'),  -- Chùa Bà Thiên Hậu #2
    (25, 9, 27, 'E2C56DB5-DFFB-48D2-B060-D0F5A71096E0', 9, 3, 'ACTIVE')  -- Chùa Bà Thiên Hậu #3
ON DUPLICATE KEY UPDATE site_id = VALUES(site_id), artifact_id = VALUES(artifact_id), status = VALUES(status);
